function writeRenamedCopy(target)
%writeRenamedCopy Write the renamed copy of this checkout, as a release
%ships it, and fail on anything renameClasses can't decide.
%   writeRenamedCopy(TARGET) writes the renamed copy of the current folder,
%   a checkout, for the release in its MCPConstants, into TARGET, with
%   writeReleaseCopy: the same renaming and the same checks as release.sh's
%   (renameForRelease), so the tree CI and the release gate test is checked
%   as the published one is. A flagged line, or a copy that isn't renamed,
%   fails the step and leaves no copy: fix it in the source, or mark a
%   flagged line renameClasses:ok once checked. CI's renamed-copy jobs and
%   the release gate call it.

% Copyright 2026 The MathWorks, Inc.

    arguments
        target (1,1) string
    end
    disp(version);
    addpath(pwd);
    addpath(fullfile(pwd, "scripts", "package"));
    writeReleaseCopy(pwd, target);
end
