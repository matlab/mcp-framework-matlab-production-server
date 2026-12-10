function problems = checkProcesses(where, probes, releases, earlierPids)
%checkProcesses C1 and C2, and the probes' own facts, for one scenario.
%   PROBLEMS = checkProcesses(WHERE, PROBES, RELEASES, EARLIERPIDS) returns
%   one line per problem, as a column. PROBES is a struct array, one
%   element per probe in the order taken, with fields archive, ok, pid,
%   count, release and multimcos. RELEASES maps each archive to the release
%   literal built into it. EARLIERPIDS lists the worker process IDs of
%   earlier scenarios. A scenario is sound only if:
%     - every archive's probes all succeeded, with a positive pid;
%     - every probe has the same pid (C1), and each archive gave one, so
%       the archives really shared a worker;
%     - the pid is new: the scenario started in a fresh worker;
%     - each archive's counter starts at 1 and only increases (C2). With a
%       ctfroot field, each copy of an archive counts on its own: a
%       redeployed archive is a new copy, with a new counter (S4);
%     - each probe reports its archive's own release, and MW_MULTIMCOS_MODE
%       unset (""). Any value turns the mode on, 0 included (MV-17), so
%       no value counts as off.

% Copyright 2026 The MathWorks, Inc.

    arguments
        where (1,1) string
        probes (1,:) struct
        releases dictionary
        earlierPids (1,:) double = []
    end
    problems = strings(0, 1);
    archives = unique([probes.archive], "stable");
    for a = archives
        mine = probes([probes.archive] == a);
        bad = mine(~[mine.ok] | ~([mine.pid] > 0));
        if ~isempty(bad)
            problems(end + 1, 1) = where + ", " + a + ": " + numel(bad) + " of " + ...
                numel(mine) + " probes failed or gave no process ID."; %#ok<AGROW>
        end
        good = mine([mine.ok] & [mine.pid] > 0);
        if isempty(good)
            problems(end + 1, 1) = where + ", " + a + ": no probe succeeded, so " + ...
                "nothing shows it shared the worker."; %#ok<AGROW>
            continue
        end
        % A redeployed archive is a new copy (<archive>_<n>), whose counter
        % starts again: count each copy on its own.
        copies = "";
        if isfield(good, "ctfroot")
            copies = string({good.ctfroot});
        end
        for copy = unique(copies, "stable")
            counts = [good(copies == copy).count];
            if counts(1) ~= 1 || any(diff(counts) <= 0)
                which = "";
                if numel(unique(copies)) > 1
                    which = " in copy " + copy;
                end
                problems(end + 1, 1) = where + ", " + a + ": its call counter" + which + ...
                    " went " + strjoin(string(counts), ", ") + "; it must start at 1 and only " + ...
                    "increase, or the worker wasn't fresh or restarted."; %#ok<AGROW>
            end
        end
        if any([good.release] ~= releases(a))
            problems(end + 1, 1) = where + ", " + a + ": a probe reported release " + ...
                strjoin(unique([good.release]), ", ") + ", not " + releases(a) + "."; %#ok<AGROW>
        end
        if any([good.multimcos] ~= "")
            problems(end + 1, 1) = where + ", " + a + ": MW_MULTIMCOS_MODE is set in " + ...
                "the worker (" + strjoin(unique([good.multimcos]), ", ") + "), so " + ...
                "the archives don't share classes."; %#ok<AGROW>
        end
    end
    pids = [probes([probes.ok] & [probes.pid] > 0).pid];
    if numel(unique(pids)) > 1
        problems(end + 1, 1) = where + ": answered by " + numel(unique(pids)) + ...
            " processes (" + strjoin(string(unique(pids)), ", ") + "), so the " + ...
            "archives didn't share one worker.";
    end
    reused = intersect(unique(pids), earlierPids);
    if ~isempty(reused)
        problems(end + 1, 1) = where + ": process " + strjoin(string(reused), ", ") + ...
            " also answered an earlier scenario, so this one didn't start in a fresh worker.";
    end
end
