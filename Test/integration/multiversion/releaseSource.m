function folder = releaseSource(repo, tag, dest)
%releaseSource Extract the framework at a release tag into a new folder.
%   FOLDER = releaseSource(REPO, TAG, DEST) writes the files of +prodserver,
%   server and bin (the prebuilt helpers, such as yaml2json) at TAG, from the git repository REPO, into DEST/TAG, and
%   returns that folder. It uses git archive, which reads the repository
%   without changing its working tree or refs.

% Copyright 2026 The MathWorks, Inc.

    arguments
        repo (1,1) string
        tag (1,1) string
        dest (1,1) string
    end
    % A trailing separator would escape the closing quote on Windows.
    while endsWith(repo, ["\", "/"])
        repo = extractBefore(repo, strlength(repo));
    end
    folder = fullfile(dest, tag);
    if isfolder(fullfile(folder, "+prodserver"))
        return
    end
    mkdir(folder);
    % A zip file and MATLAB's unzip, not a pipe into tar: on Windows, the tar
    % that comes with Git reads a drive letter as a remote host name.
    % Only the folders the tag has: 1.3 and earlier have no server folder.
    [~, top] = system(sprintf('git -C "%s" ls-tree --name-only "%s"', repo, tag));
    paths = intersect(["+prodserver", "server", "bin"], splitlines(string(strtrim(top))));
    zipFile = fullfile(dest, tag + ".zip");
    cmd = sprintf('git -C "%s" archive --format=zip -o "%s" "%s" %s', ...
        repo, zipFile, tag, strjoin(paths, " "));
    [status, out] = system(cmd);
    if status ~= 0 || ~isfile(zipFile)
        error("xv:ReleaseSource", "Can't extract %s from %s: %s", tag, repo, out);
    end
    unzip(zipFile, folder);
    delete(zipFile);
    if ~isfolder(fullfile(folder, "+prodserver"))
        error("xv:ReleaseSource", "%s at %s has no +prodserver folder.", repo, tag);
    end
end
