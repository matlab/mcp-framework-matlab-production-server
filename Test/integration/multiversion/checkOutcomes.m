function problems = checkOutcomes(where, expected, actual)
%checkOutcomes C5: each step's outcome against the archive's reference.
%   PROBLEMS = checkOutcomes(WHERE, EXPECTED, ACTUAL) compares two struct
%   arrays with fields step and outcome, by step name, and returns one line
%   per difference, prefixed with WHERE, as a column: a changed outcome, a
%   step with no reference, and a reference step that didn't run.

% Copyright 2026 The MathWorks, Inc.

    arguments
        where (1,1) string
        expected (1,:) struct
        actual (1,:) struct
    end
    problems = strings(0, 1);
    reference = dictionary(string.empty, string.empty);
    for k = 1:numel(expected)
        reference(expected(k).step) = expected(k).outcome;
    end
    for k = 1:numel(actual)
        step = actual(k).step;
        if ~isKey(reference, step)
            problems(end + 1, 1) = where + ": step " + step + " has no reference outcome."; %#ok<AGROW>
        elseif reference(step) ~= actual(k).outcome
            problems(end + 1, 1) = where + ": " + step + newline + ...
                "    expected " + reference(step) + newline + ...
                "    got      " + actual(k).outcome; %#ok<AGROW>
        end
    end
    ran = string.empty;
    if ~isempty(actual)
        ran = [actual.step];
    end
    if ~isempty(expected)
        for step = setdiff([expected.step], ran)
            problems(end + 1, 1) = where + ": step " + step + " didn't run."; %#ok<AGROW>
        end
    end
end
