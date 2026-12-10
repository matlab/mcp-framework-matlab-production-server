function [text, changes, ns, fl] = renameFrameworkNames(text, file, renaming)
%renameFrameworkNames Rewrite the names of moved framework classes in TEXT.
%   [TEXT, CHANGES, NS, FL] = renameFrameworkNames(TEXT, FILE, RENAMING)
%   replaces every whole dotted name in TEXT that is, or starts with, a
%   class RENAMING moves (classRenaming): in code, import lines, string
%   literals and comments alike. prodserver.mcp.io.Foo.bar
%   names the class prodserver.mcp.io.Foo and keeps its method.
%     - A wildcard import of a namespace that holds a moved class imports
%       both namespaces: the old one keeps its functions.
%     - A namespace name in a matlab.metadata.Namespace.fromName or
%       meta.package.fromName call follows the classes.
%   A line marked "renameClasses:ok" has been checked by a person: a
%   namespace name on it stays as it is, and nothing on it is flagged.
%
%   TEXT is characters, one per byte, as readFileBytes reads a file:
%   the names are ASCII, so bytes outside them are unchanged.
%   FILE names the text in the tables, and only its extension matters:
%   flags are for .m files.
%
%   CHANGES - table of the names replaced (Line, From, To);
%   NS      - table of namespace strings rewritten (File, Line, From, To);
%   FL      - table of what a person must check (File, Line, Reason, Text).
%
%   The renaming script (scripts/package/renameClasses.m) and build's
%   rewrite of wrapper files (rewriteWrapper) both use this.

% Copyright 2026 The MathWorks, Inc.

    arguments
        text char
        file (1,1) string
        renaming struct
    end

    changes = table(zeros(0, 1), string.empty(0, 1), string.empty(0, 1), ...
        VariableNames=["Line", "From", "To"]);
    ns = prodserver.mcp.internal.emptyRenamingTable("namespaces");
    fl = prodserver.mcp.internal.emptyRenamingTable("flags");
    if isempty(renaming)
        return
    end
    nameMap = renaming.Names;
    spaces = renaming.Spaces;
    stem = renaming.Stem;
    isM = endsWith(file, ".m", IgnoreCase=true);

    topStarts = [1, find(text == newline) + 1];
    % The namespace prodserver.mcp itself holds moved classes (MCPConstants,
    % WireEncoding and more) and functions that stay, so a wildcard import
    % of it, or a search of it, needs a person: the pattern below needs a
    % segment after "mcp", and doesn't see it. Two forms: an import
    % statement, and the name as a whole string ("prodserver.mcp", as
    % Namespace.fromName takes it). A doubled quote is inside a string of
    % code, a message or a test's fixture, and doesn't count.
    bare = [regexp(text, "(?m)^\s*import\s+prodserver\.mcp\.\*", "start"), ...
        regexp(text, "(?<![""'])[""']prodserver\.mcp[""'](?![""'])", "start")];
    for s = sort(bare)
        lineNo = find(topStarts <= s, 1, "last");
        lineText = lineAt(text, topStarts, lineNo);
        if isM && ~prodserver.mcp.internal.isCommentLine(lineText) && ~contains(lineText, "renameClasses:ok")
            fl(end + 1, :) = {file, lineNo, "Names the namespace prodserver.mcp, " + ...
                "which holds moved classes and functions that stay", lineText}; %#ok<AGROW>
        end
    end
    % A whole dotted name: not preceded by a name character or a dot.
    [starts, ends, tokens] = regexp(text, prodserver.mcp.internal.frameworkNamePattern(), ...
        "start", "end", "match");
    if isempty(starts)
        % Nothing to rewrite, but a name built from pieces is still flagged
        % (release review: a file with no whole name skipped the check).
        fl = [fl; builtFromPieces(text, file)];
        return
    end
    lineStarts = [1, find(text == newline) + 1];
    moving = keys(nameMap);
    pieces = strings(1, 2 * numel(starts) + 1);
    last = 1;
    for k = 1:numel(starts)
        name = string(tokens{k});
        replacement = name;
        lineNo = find(lineStarts <= starts(k), 1, "last");
        lineText = lineAt(text, lineStarts, lineNo);
        cls = owningClass(name, moving);
        if cls ~= ""
            replacement = nameMap(cls) + extractAfter(name, cls);
        elseif ismember(name, spaces)
            following = text(ends(k) + 1:min(end, ends(k) + 2));
            continued = regexp(text(ends(k) + 1:min(end, ends(k) + 200)), ...
                "^\.\s*\.\.\.[^\n]*\n\s*(\w+)", "tokens", "once");
            if contains(lineText, "renameClasses:ok")
                % Checked by a person: the namespace stays as it is, even
                % in a search (build's check for other framework copies).
            elseif startsWith(following, ".*")
                % The namespace keeps its functions, and its classes move:
                % import both. MATLAB's import takes several names.
                replacement = name + ".* " + stem + extractAfter(name, "prodserver.mcp.");
            elseif ~isempty(continued)
                % A dotted name split across lines with "...".
                whole = name + "." + continued{1};
                if owningClass(whole, moving) ~= ""
                    fl(end + 1, :) = {file, lineNo, ...
                        "A moved class's name is split across lines; join it", lineText}; %#ok<AGROW>
                end
            elseif contains(lineText, "Namespace.fromName") || contains(lineText, "meta.package.fromName")
                replacement = stem + extractAfter(name, "prodserver.mcp.");
                ns(end + 1, :) = {file, lineNo, name, replacement}; %#ok<AGROW>
            elseif ~prodserver.mcp.internal.isCommentLine(lineText) && isM
                fl(end + 1, :) = {file, lineNo, ...
                    "Names a namespace that holds moved classes; left as it is", lineText}; %#ok<AGROW>
            end
        end
        if replacement ~= name
            changes(end + 1, :) = {lineNo, name, replacement}; %#ok<AGROW>
        end
        pieces(2 * k - 1) = string(text(last:starts(k) - 1));
        pieces(2 * k) = replacement;
        last = ends(k) + 1;
    end
    pieces(end) = string(text(last:end));
    text = char(join(pieces, ""));
    fl = [fl; builtFromPieces(text, file)];   % in the rewritten text's lines
end

function fl = builtFromPieces(text, file)
%builtFromPieces The lines of code in TEXT, an .m file, with a string that
%builds a framework name from pieces, which can't be renamed. Like the
%other flags, not in comments or other kinds of file.
    fl = prodserver.mcp.internal.emptyRenamingTable("flags");
    if ~endsWith(file, ".m", IgnoreCase=true)
        return
    end
    lineStarts = [1, find(text == newline) + 1];
    built = regexp(text, "[""']prodserver\.mcp(\.\w+)*\.?[""']\s*\+", "start");
    for s = built
        lineNo = find(lineStarts <= s, 1, "last");
        lineText = lineAt(text, lineStarts, lineNo);
        if ~prodserver.mcp.internal.isCommentLine(lineText) && ~contains(lineText, "renameClasses:ok")
            fl(end + 1, :) = {file, lineNo, "Builds a framework name from pieces", lineText}; %#ok<AGROW>
        end
    end
end

function cls = owningClass(name, moving)
%owningClass The moved class NAME is, or whose member NAME names; "" if none.
    cls = "";
    hit = moving(name == moving | arrayfun(@(c) startsWith(name, c + "."), moving));
    if ~isempty(hit)
        [~, i] = max(strlength(hit));
        cls = hit(i);
    end
end

function t = lineAt(text, lineStarts, n)
    if n < numel(lineStarts)
        t = string(text(lineStarts(n):lineStarts(n + 1) - 1));
    else
        t = string(text(lineStarts(n):end));
    end
    t = strtrim(t);
end

