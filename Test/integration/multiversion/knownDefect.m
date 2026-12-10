function [known, rest] = knownDefect(problems, current, earlier)
%knownDefect Split off the problems MATLAB R2027a's alias defect explains
%(implementation plan MV-16, MV-18), so a pair can pass with nothing else.
%   [KNOWN, REST] = knownDefect(PROBLEMS, CURRENT, EARLIER) takes a pair's
%   problems, CURRENT and EARLIER being the archives of the current build
%   and an earlier release. On R2027a without g4517826, meta.package.fromName
%   fails in every archive but a worker's first, and 1.6.0 calls it. So in
%   S2 and S4, where CURRENT loads first, EARLIER's requests fail. KNOWN
%   holds only these, from S2 or S4 and naming EARLIER:
%     - a step whose outcome is the meta.package.fromName error, or a step
%       skipped because an earlier one failed;
%     - a probe that failed with that error, and the two problems that
%       follow from no probe succeeding.
%   Everything else is in REST, as a column: any problem of CURRENT's, any
%   in S1 or S3, any other error. If no problem shows the meta.package
%   error itself, KNOWN is empty and REST holds them all.
%
%   Remove it once CI's MATLAB has g4517826: then the pair should pass with
%   KNOWN empty.

% Copyright 2026 The MathWorks, Inc.

    arguments
        problems (:,1) string
        current (1,1) string
        earlier (1,1) string
    end
    defect = "Unable to resolve the name 'meta.package.fromName'";
    s2 = (pattern("S2 (") | "S4 (") + current + " first)" + optionalPattern(" round " + digitsPattern) + ...
        ", " + earlier + ": ";
    mine = startsWith(problems, s2);
    body = extractAfter(problems(mine), s2);
    got = extractAfter(body, newline + "    got      ");   % a step's outcome; missing otherwise
    isStep = ~ismissing(got);
    got(~isStep) = "";
    step = isStep & (contains(got, defect) | startsWith(got, "SKIPPED:"));
    probe = ~isStep & startsWith(body, "the probe failed: ") & contains(body, defect);
    follows = ~isStep & (matches(body, digitsPattern + " of " + digitsPattern + ...
        " probes failed or gave no process ID.") | ...
        body == "no probe succeeded, so nothing shows it shared the worker.");
    explained = false(size(problems));
    explained(mine) = step | probe | follows;
    if ~any(contains(problems(explained), defect))
        explained(:) = false;
    end
    known = problems(explained);
    rest = problems(~explained);
end
