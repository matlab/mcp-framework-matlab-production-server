function out = problemWhere(label, round, archive, opts)
%problemWhere Where in a scenario a problem was found, in the one form
%every check writes and every rule reads.
%   WHERE = problemWhere(LABEL, ROUND, ARCHIVE) is the start of a problem
%   line found in round ROUND of scenario LABEL, for ARCHIVE:
%   "S4 (xvCurA first) round 3, xvRelv1_6_0". runScenario writes it.
%
%   ROUNDS = problemWhere(LABEL, [], ARCHIVE, Lines=PROBLEMS) reads it
%   back: for each line of PROBLEMS, the round it names for ARCHIVE in
%   scenario LABEL, or NaN if it names none (a scenario-wide line, another
%   archive, another scenario). expectedCrash and knownDefect read rounds
%   this way, so the form lives in one place.

% Copyright 2026 The MathWorks, Inc.

    arguments
        label (1,1) string
        round double
        archive (1,1) string
        opts.Lines string = missing
    end
    if isscalar(opts.Lines) && ismissing(opts.Lines)
        out = label + " round " + round + ", " + archive;
        return
    end
    lines = opts.Lines(:);
    out = NaN(size(lines));
    where = "^" + regexptranslate("escape", label) + " round (\d+), " + ...
        regexptranslate("escape", archive) + ":";
    for k = 1:numel(lines)
        t = regexp(lines(k), where, "tokens", "once");
        if ~isempty(t)
            out(k) = str2double(t(1));
        end
    end
end
