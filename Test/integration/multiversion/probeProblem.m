function p = probeProblem(archive, text)
%probeProblem The problem a failed probe reports.
%   P = probeProblem(ARCHIVE, TEXT) is "<ARCHIVE>: the probe failed: <TEXT>",
%   TEXT being the failure as outcomeText writes it. tCrossRelease writes
%   it; knownDefect and the unit tests read it, so they share this form.

% Copyright 2026 The MathWorks, Inc.

    arguments
        archive (1,1) string
        text (1,1) string
    end
    p = archive + ": the probe failed: " + text;
end
