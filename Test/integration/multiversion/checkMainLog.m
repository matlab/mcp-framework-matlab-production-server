function problems = checkMainLog(where, logText)
%checkMainLog C4 and C8, from a scenario's part of the instance's main.log.
%   PROBLEMS = checkMainLog(WHERE, LOGTEXT) returns, as a column: a line if
%   LOGTEXT is empty (every scenario logs its requests, so an empty slice
%   means the log wasn't read, and the checks would pass without looking);
%   one listing any worker start or exit (C4: the scenario began after the
%   worker started, so any is a restart or a crash); and one listing any
%   class-system error (C8).

% Copyright 2026 The MathWorks, Inc.

    arguments
        where (1,1) string
        logText (1,1) string
    end
    problems = strings(0, 1);
    if strlength(strtrim(logText)) == 0
        problems(end + 1, 1) = where + ": main.log has nothing for this scenario, " + ...
            "so C4 and C8 couldn't be checked.";
        return
    end
    lines = splitlines(logText);
    restarts = lines(contains(lines, workerLinePattern()));
    if ~isempty(restarts)
        problems(end + 1, 1) = where + ": a worker started or exited during the scenario:" + ...
            newline + strjoin("    " + restarts, newline);
    end
    classErrors = lines(contains(lines, ["MATLAB:class:", "MATLAB:ClassUstring:"]));
    if ~isempty(classErrors)
        problems(end + 1, 1) = where + ": class-system errors in main.log:" + ...
            newline + strjoin("    " + classErrors, newline);
    end
end
