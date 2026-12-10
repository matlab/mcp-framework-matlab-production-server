function changes = rewriteWrapper(copy, source, renaming, opts)
%rewriteWrapper Rename the framework classes build's copy of a file names.
%   CHANGES = rewriteWrapper(COPY, SOURCE) rewrites, in COPY, the names of
%   the framework classes a renamed copy of the framework moved, as the
%   renaming script rewrote the framework's own files. COPY is the file
%   build copied from the user's SOURCE into its output folder: a wrapper
%   given as wrapper=, or a tool function that is its own entry point. The
%   user's own file never changes. In a renamed toolbox, nothing exists
%   at a class's plain name, so without this a hand-written wrapper would
%   fail in the archive.
%
%   CHANGES is a table (Line, From, To) of the names replaced. Each is
%   also printed. A plain-named framework, such as a source tree, has no
%   list of moved classes (classRenaming), and nothing changes.
%
%   Warnings, which don't stop the build:
%     prodserver:mcp:UnknownFrameworkName - a name under prodserver.mcp left
%       in the copy that is neither a moved class nor a class, function or
%       namespace this framework has. It may be in a comment, or on a path
%       that never runs.
%     prodserver:mcp:FrameworkNameNotRewritten - a name the matcher can't
%       follow: split over lines with "...", built from pieces, or a
%       namespace that holds moved classes, named on its own.
%
%   rewriteWrapper(COPY, SOURCE, RENAMING) uses RENAMING (classRenaming)
%   instead of this framework's list, as the unit tests do;
%   rewriteWrapper(..., Quiet=true) prints nothing.

% Copyright 2026 The MathWorks, Inc.

    arguments
        copy (1,1) string {mustBeFile}
        source (1,1) string {mustBeFile}
        renaming struct = prodserver.mcp.internal.classRenaming()
        opts.Quiet (1,1) logical = false
    end

    changes = table(zeros(0, 1), string.empty(0, 1), string.empty(0, 1), ...
        VariableNames=["Line", "From", "To"]);
    if isempty(renaming)
        return
    end
    % Only build's copy may change. Copying a file onto itself fails
    % before this, but a later change to the copying mustn't turn this
    % into an edit of the user's file.
    if fullPath(copy) == fullPath(source)
        error("prodserver:mcp:WrapperIsSource", ...
            "The copy of %s to rewrite is the file itself. build rewrites only its own copies.", ...
            source);
    end

    text = prodserver.mcp.internal.readFileBytes(copy);
    [text, changes, ~, flagged] = ...
        prodserver.mcp.internal.renameFrameworkNames(text, copy, renaming);
    if height(changes) > 0
        % A copy of a read-only file is read-only too.
        fileattrib(copy, "+w");
        prodserver.mcp.internal.writeFileBytes(copy, text);
    end
    if ~opts.Quiet
        for k = 1:height(changes)
            fprintf("build: %s, line %d: %s is %s in this release\n", ...
                copy, changes.Line(k), changes.From(k), changes.To(k));
        end
    end
    for k = 1:height(flagged)
        warning("prodserver:mcp:FrameworkNameNotRewritten", ...
            "%s, line %d: %s. build couldn't rewrite it for this release: %s", ...
            copy, flagged.Line(k), flagged.Reason(k), flagged.Text(k));
    end
    unknownNames(text, copy, renaming.Stem);
end

function unknownNames(text, file, stem)
%unknownNames Warn about each name under prodserver.mcp in TEXT that names
%nothing this framework has.
    [starts, tokens] = regexp(text, prodserver.mcp.internal.frameworkNamePattern(), ...
        "start", "match");
    lineStarts = [1, find(text == newline) + 1];
    known = dictionary(string.empty, logical.empty);
    for k = 1:numel(starts)
        name = string(tokens{k});
        if ~isKey(known, name)
            known(name) = isKnown(name, stem);
        end
        if ~known(name)
            line = find(lineStarts <= starts(k), 1, "last");
            warning("prodserver:mcp:UnknownFrameworkName", ...
                "%s, line %d: %s isn't a class, function or namespace in this " + ...
                "release of the framework. A wrapper that runs that line will fail.", ...
                file, line, name);
        end
    end
end

function tf = isKnown(name, stem)
%isKnown Whether NAME is a class, function or namespace of this framework,
%or a member of a class or function's result. A namespace as a prefix
%doesn't count: prodserver.mcp.io.Foo isn't known because prodserver.mcp.io
%is.
    tf = true;
    if startsWith(name, stem) || isEntity(name) || isNamespace(name)
        return
    end
    parts = split(name, ".")';
    for k = numel(parts) - 1:-1:3
        if isEntity(join(parts(1:k), "."))
            return
        end
    end
    tf = false;
end

function tf = isEntity(name)
%isEntity A function or class on the path. exist doesn't see a function
%in a namespace; which does.
    tf = strlength(string(which(name))) > 0 || exist(name, "class") == 8;
end

function tf = isNamespace(name)
    tf = ~isempty(matlab.metadata.Namespace.fromName(name));
end

function p = fullPath(file)
%fullPath The absolute path of the existing FILE, for comparing two names.
    d = dir(file);
    p = string(fullfile(d.folder, d.name));
    if ispc
        p = lower(p);
    end
end

