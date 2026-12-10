function p = workerLinePattern(kind)
%workerLinePattern The pattern of MPS's main.log lines for a worker starting
%or exiting (C4).
%   P = workerLinePattern("exited") matches "Worker 1 exited unexpectedly
%   with code 9"; workerLinePattern("started") matches "Worker 2 started
%   (replacing worker 1)"; workerLinePattern() matches either. checkMainLog
%   and tCrossRelease's crash handling use it, and tCrossRelease checks that
%   the log shows a worker starting at all, so a change in MPS's wording
%   fails loudly instead of hiding every restart (measured: CI, 2026-11-18).

% Copyright 2026 The MathWorks, Inc.

    arguments
        kind (1,1) string {mustBeMember(kind, ["started", "exited", "any"])} = "any"
    end
    verb = "(started|exited)";
    if kind ~= "any"
        verb = kind;
    end
    p = regexpPattern("Worker \d+ " + verb);
end
