function [known, which, others] = knownCrash(dumps, pids)
%knownCrash Is a worker's crash MCOS's path-management assertion
%(implementation plan MV-23)?
%   [KNOWN, WHICH, OTHERS] = knownCrash(DUMPS, PIDS) reads the MATLAB crash dumps
%   DUMPS (file paths) whose names, matlab_crash_dump.<pid>-<n>, carry one
%   of the process IDs PIDS: the workers that answered in the scenario. A
%   dump of another process proves nothing about this one. KNOWN is true
%   if any of them shows the assertion that deploying, redeploying or
%   removing an archive can trigger in MATLAB R2027a, whatever the
%   archives' framework versions: Path::GetMainEntryPtrForEntry, with
%   "cacheItem != nullptr" (src/Path.cpp). WHICH names those dumps, and
%   OTHERS the dumps of these processes that show something else. A
%   caller that sets a crash aside must require OTHERS to be empty, and
%   WHICH to account for every worker exit.
%
%   With no dump, or none of these processes, KNOWN is false: a crash is
%   set aside only when its dump shows what it was.

% Copyright 2026 The MathWorks, Inc.

    arguments
        dumps (:,1) string
        pids (1,:) double
    end
    markers = ["Path::GetMainEntryPtrForEntry", "cacheItem != nullptr"];
    which = strings(0, 1);
    others = strings(0, 1);
    for d = dumps'
        [~, name, ext] = fileparts(d);
        pid = str2double(extract(name + ext, ...
            lookBehindBoundary("matlab_crash_dump.") + digitsPattern + lookAheadBoundary("-")));
        if isempty(pid) || ~ismember(pid(1), pids)
            continue
        end
        try
            text = string(fileread(d));
        catch
            others(end + 1, 1) = name + ext; %#ok<AGROW>   % unreadable: it may show anything
            continue
        end
        if all(contains(text, markers))
            which(end + 1, 1) = name + ext; %#ok<AGROW>
        else
            others(end + 1, 1) = name + ext; %#ok<AGROW>
        end
    end
    known = ~isempty(which);
end
