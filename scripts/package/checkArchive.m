function [problems, classes] = checkArchive(ctf, release, opts)
%checkArchive Check that an archive holds only one release's framework classes.
%   PROBLEMS = checkArchive(CTF, RELEASE) lists, as a string column, what's
%   wrong with the framework classes in the deployable archive CTF, built
%   with the toolbox renameClasses wrote for RELEASE ("1.7.1"):
%     - a class of the manifest (scripts/package/classManifest.json) under
%       its plain name: a rename class that renameClasses missed, or a
%       desktop or test class, which must never reach a worker;
%     - a class under another release's prodserver.mcp.internal.r<release>;
%     - no MCPConstants for RELEASE: the archive doesn't hold the renamed
%       classes at all.
%   It goes by file names (an archive's code may be encrypted): a file at
%   a manifest class's path is that class. An empty PROBLEMS means the
%   archive passes.
%
%   [PROBLEMS, CLASSES] = checkArchive(...) also returns the dotted names of
%   the framework files the archive holds under RELEASE's namespace.
%
%   checkArchive(..., Manifest=FILE) reads another manifest.
%
%   Implementation plan slice 4 (the archive file check).

% Copyright 2026 The MathWorks, Inc.

    arguments
        ctf (1,1) string {mustBeFile}
        release (1,1) string
        opts.Manifest (1,1) string = fullfile(fileparts(mfilename("fullpath")), "classManifest.json")
    end

    [listed, kinds] = readClassManifest(opts.Manifest);
    % In a renamed copy the manifest itself names the renamed classes: take
    % each back to its plain name.
    listed = prodserver.mcp.internal.plainClassName(listed);

    % The archive is a zip file. Its entries' names, relative to the folder
    % above +prodserver, as dotted names.
    folder = tempname;
    cleanup = onCleanup(@() removeFolder(folder));
    files = string(unzip(ctf, folder));
    files = replace(files, "\", "/");
    files = files(contains(files, "/+prodserver/") & endsWith(files, ".m"));
    rel = "+prodserver/" + extractAfter(files, "/+prodserver/");
    names = erase(extractBefore(rel, strlength(rel) - 1), "+");
    names = replace(names, "/", ".");
    names = unique(names(:));

    problems = strings(0, 1);
    for i = 1:numel(names)
        hit = listed == names(i);
        if any(hit)
            problems(end + 1, 1) = sprintf("%s: a %s class under its plain name", ...
                names(i), kinds(hit)); %#ok<AGROW>
        end
    end
    own = prodserver.mcp.internal.releaseNamespace(release) + ".";
    [~, theirs] = prodserver.mcp.internal.plainClassName(names);
    others = names(~ismissing(theirs) & ~startsWith(names, own));
    for i = 1:numel(others)
        problems(end + 1, 1) = others(i) + ": another release's class"; %#ok<AGROW>
    end
    if ~ismember(own + "MCPConstants", names)
        problems(end + 1, 1) = own + "MCPConstants is missing: the archive doesn't " + ...
            "hold release " + release + "'s renamed classes";
    end
    classes = names(startsWith(names, own));
end

function removeFolder(folder)
    if isfolder(folder)
        rmdir(folder, "s");
    end
end
