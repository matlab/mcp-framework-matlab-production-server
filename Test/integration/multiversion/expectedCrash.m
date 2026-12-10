function [verdict, kept, setAside] = expectedCrash(label, problems, archive, moves, crash, ran, exits)
%expectedCrash Did an earlier release's archive fail after S4's redeploys,
%as it's expected to (implementation plan MV-24)?
%   Releases before 1.7.1 save enumerations in their definitions. After a
%   redeploy in the worker, such an archive fails: on Linux R2027a its new
%   copy crashes the worker loading them; on R2026b it fails to load its
%   definitions, its enumerations show "[]", or it crashes. The test
%   requires a failure of some kind, so that its going away shows: then
%   MATLAB may have fixed it, and the exception can go. It judges whether
%   the archive worked, not how it failed, so no form needs matching.
%
%   [VERDICT, KEPT, SETASIDE] = expectedCrash(LABEL, PROBLEMS, ARCHIVE,
%   MOVES, CRASH, RAN, EXITS) takes scenario LABEL's PROBLEMS (a column:
%   process problems and outcome differences together), the earlier
%   release's ARCHIVE, the scenario's MOVES (struct array: archive, and the
%   round it was deployed again before), its first CRASH (struct: archive,
%   round; empty if none), RAN (struct array: archive, round, one per round
%   in which the archive made a request) and EXITS, the number of worker
%   exits in its part of main.log. VERDICT is:
%     "appeared"  ARCHIVE had problems in its rounds from the first move
%                 on, or its request then crashed the worker. SETASIDE
%                 holds those problems, and the counts of its failed
%                 probes. If its request caused the scenario's only worker
%                 exit, SETASIDE also holds what that restart causes: one
%                 process no longer answering everything, counters
%                 starting again, and the worker lines in main.log. With
%                 more than one exit, those stay: another crash happened.
%                 KEPT holds the rest, which still count: every problem of
%                 the current build, everything before the first move, and
%                 the other checks of ARCHIVE's probes, such as its old
%                 copy still answering.
%     "missing"   ARCHIVE made requests after the first move, with no
%                 problem: it worked. KEPT holds every problem; the caller
%                 adds that the expected failure didn't appear.
%     "other"     No move, or ARCHIVE made no request after one. KEPT
%                 holds every problem.

% Copyright 2026 The MathWorks, Inc.

    arguments
        label (1,1) string
        problems (:,1) string
        archive (1,1) string
        moves struct
        crash struct
        ran struct
        exits (1,1) double {mustBeNonnegative, mustBeInteger}
    end
    kept = problems;
    setAside = strings(0, 1);
    verdict = "other";
    if isempty(moves)
        return
    end
    first = min([moves.round]);
    % The round each line names for ARCHIVE, in runScenario's form.
    after = problemWhere(label, [], archive, Lines=problems) >= first;
    crashed = ~isempty(crash) && crash(1).archive == archive && crash(1).round >= first;
    named = startsWith(problems, label + ", " + archive + ": ");
    mine = after | (named & (contains(problems, "probes failed or gave no process ID") | ...
        contains(problems, "no probe succeeded")));
    if crashed && exits == 1
        mine = mine | (startsWith(problems, label) & ( ...
            contains(problems, "so the archives didn't share one worker") | ...
            contains(problems, ": its call counter") | ...
            contains(problems, "a worker started or exited during the scenario")));
    end
    reached = ~isempty(ran) && any([ran.archive] == archive & [ran.round] >= first);
    if any(after) || crashed
        verdict = "appeared";
        setAside = problems(mine);
        kept = problems(~mine);
    elseif reached
        verdict = "missing";
    end
end
