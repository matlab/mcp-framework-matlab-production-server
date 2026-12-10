function problems = findCrashes(where, outcomes)
%findCrashes C3: outcomes that show a worker died during the request.
%   PROBLEMS = findCrashes(WHERE, OUTCOMES) returns one line, as a column,
%   per outcome in OUTCOMES (fields step and outcome) that carries a crash's
%   signature. When a worker dies mid-request, MPS answers 500 with an
%   empty body; the framework client raises that as
%   prodserver:mcp:ServerError, "... failed with error code 500: ...",
%   ending "Body:  (empty)" (requireSuccess; measured), or with no "Body:"
%   part at all. A 500 that carries a body is a server answer, not a crash.
%   On Windows the request may also fail with "The pipe has been ended".

% Copyright 2026 The MathWorks, Inc.

    arguments
        where (1,1) string
        outcomes (1,:) struct
    end
    problems = strings(0, 1);
    for k = 1:numel(outcomes)
        text = outcomes(k).outcome;
        emptyBody500 = startsWith(text, "ERROR prodserver:mcp:ServerError:") && ...
            contains(text, "failed with error code 500") && ...
            (~contains(text, "Body:") || ~isempty(regexp(text, "Body:\s*\(empty\)\s*$", "once")));
        brokenPipe = contains(text, "pipe has been ended", IgnoreCase=true);
        if emptyBody500 || brokenPipe
            problems(end + 1, 1) = where + ": the worker crashed during " + ...
                outcomes(k).step + ": " + text; %#ok<AGROW>
        end
    end
end
