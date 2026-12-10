function problems = checkClasses(archive, classes, release)
%checkClasses C6 and C7: the framework classes a current-build archive
%loaded in a worker, across S2 and S3.
%   PROBLEMS = checkClasses(ARCHIVE, CLASSES, RELEASE) returns one line per
%   problem, as a column. CLASSES are the prodserver.mcp.* names xvProbe's
%   inmem listed for ARCHIVE. RELEASE is the release the framework under
%   test was renamed for ("1.7.1"), or "" for a plain-named tree (a clone).
%     C6  With a RELEASE, every class is in prodserver.mcp.internal.r<RELEASE>:
%         a plain-named class, or another release's, loading in a worker is
%         what renaming exists to stop. Names only: inmem lists an archive's
%         own files even when another archive's shape is in use.
%     C7  The classes cover runtimeClasses, the ones the call set is known
%         to load (implementation plan MV-1). Fewer means the call set
%         stopped reaching some, and a pair could pass without touching a
%         class that clashes.
%   Earlier releases' archives aren't checked: their classes differ.

% Copyright 2026 The MathWorks, Inc.

    arguments
        archive (1,1) string
        classes (1,:) string
        release (1,1) string
    end
    problems = strings(0, 1);
    if release ~= ""                                                     % C6
        own = prodserver.mcp.internal.releaseNamespace(release) + ".";
        outside = classes(~startsWith(classes, own));
        for c = outside
            problems(end + 1, 1) = archive + ": C6: loaded " + c + ...
                ", which isn't in " + extractBefore(own, strlength(own)); %#ok<AGROW>
        end
    end
    % C7: compare names relative to the framework's root, so that a plain
    % tree and a renamed one share one list.
    relative = extractAfter(prodserver.mcp.internal.plainClassName(classes), ...
        prodserver.mcp.internal.releaseNamespace(Form="root") + ".");
    missing = setdiff(runtimeClasses(), relative, "stable");
    if ~isempty(missing)
        problems(end + 1, 1) = archive + ": C7: S2 and S3 never loaded " + ...
            strjoin(missing, ", ") + ", so they couldn't show a clash. Extend " + ...
            "the call set, or, if a worker no longer uses them, update runtimeClasses.";
    end
end
