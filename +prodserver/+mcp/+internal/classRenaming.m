function r = classRenaming(varargin)
%classRenaming The framework classes a renamed copy moved, and where to.
%   R = classRenaming(PLAIN, NEW) is the renaming that moves each class
%   PLAIN(k) ("prodserver.mcp.io.Foo") to NEW(k)
%   ("prodserver.mcp.internal.r1_7_1.io.Foo"). Every NEW must be
%   the release namespace followed by the rest of its PLAIN.
%
%   R = classRenaming(FILE) reads the list the renaming script writes into
%   a renamed copy (Constants.RenamedClassesFile): one class per line, its
%   plain name and its new name separated by a space; a line that starts
%   with # is a comment. R is empty when there's no such file.
%
%   R = classRenaming() reads that list from this framework. R is empty
%   when this is a plain-named framework, such as a source tree. A renamed
%   copy (isRenamedCopy) without its list is an error,
%   prodserver:mcp:NoRenamingList: build would otherwise leave a
%   hand-written wrapper's plain names as they are, and say nothing.
%
%   R = classRenaming(FILE, Required=true) is the same error when FILE
%   doesn't exist (classRenaming() passes isRenamedCopy()).
%
%   R is a struct, the input renameFrameworkNames takes:
%     Names  - dictionary from each plain name to its new name;
%     Spaces - the namespaces that hold a moved class, directly or below
%              (a wildcard import or a namespace search of one has to
%              follow the classes);
%     Stem   - the release namespace, with a trailing dot.
%
%   The renaming script (scripts/package/renameClasses.m) and build both
%   use this, so the names they rewrite can't drift apart.

% Copyright 2026 The MathWorks, Inc.

    required = false;
    if nargin == 3 && strcmpi(string(varargin{2}), "Required")
        required = logical(varargin{3});
        varargin = varargin(1);
    end
    if numel(varargin) == 2
        [plain, new] = deal(string(varargin{1}), string(varargin{2}));
    else
        if isscalar(varargin)
            file = string(varargin{1});
        else
            file = fullfile(fileparts(mfilename("fullpath")), ...
                prodserver.mcp.internal.r1_7_1.internal.Constants.RenamedClassesFile);
            required = prodserver.mcp.internal.isRenamedCopy();
        end
        r = struct.empty;
        if ~isfile(file)
            if required
                error("prodserver:mcp:NoRenamingList", "This copy of the " + ...
                    "framework is renamed, but its list of renamed classes, %s, " + ...
                    "is missing, so build can't rename the framework classes " + ...
                    "a hand-written wrapper names. Reinstall the toolbox, or " + ...
                    "write the renamed copy again (renameClasses).", file);
            end
            return
        end
        [plain, new] = readList(file);
    end
    plain = reshape(plain, 1, []);
    new = reshape(new, 1, []);
    if isempty(plain)
        r = struct.empty;
        return
    end
    prefix = "prodserver.mcp.";
    rest = extractAfter(plain, prefix);
    if numel(new) ~= numel(plain) || any(ismissing(rest)) || any(~endsWith(new, "." + rest))
        error("prodserver:mcp:BadRenaming", ...
            "Each new class name must be a release namespace followed by the rest of its plain name.");
    end
    stems = extractBefore(new, strlength(new) - strlength(rest) + 1);
    if any(stems ~= stems(1))
        error("prodserver:mcp:BadRenaming", ...
            "Every class must move to the same release namespace, not %s.", ...
            join(unique(stems), ", "));
    end
    spaces = string.empty;
    for c = plain
        parts = split(c, ".")';
        for k = 3:numel(parts) - 1
            spaces(end + 1) = join(parts(1:k), "."); %#ok<AGROW>
        end
    end
    r = struct("Names", dictionary(plain, new), "Spaces", unique(spaces), ...
        "Stem", stems(1));
end

function [plain, new] = readList(file)
    lines = strtrim(readlines(file, EmptyLineRule="skip"));
    lines = lines(strlength(lines) > 0 & ~startsWith(lines, "#"));
    parts = split(lines, " ");
    if isempty(lines)
        [plain, new] = deal(string.empty);
    elseif isscalar(lines)
        [plain, new] = deal(parts(1), parts(2));
    else
        [plain, new] = deal(parts(:, 1), parts(:, 2));
    end
end
