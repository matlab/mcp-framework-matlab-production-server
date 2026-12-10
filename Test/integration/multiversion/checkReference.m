function problems = checkReference(archive, outcomes, required)
%checkReference Is an archive's S1 reference good enough to compare with?
%   PROBLEMS = checkReference(ARCHIVE, OUTCOMES, REQUIRED) returns one line
%   per problem, as a column. OUTCOMES (fields step and outcome) is the
%   archive's call set in a fresh worker. REQUIRED lists the protocol
%   revisions the archive must serve: for each, "connect" must succeed,
%   "xvAdd ok" must return 5, and "tools/list" must list xvAdd. When the
%   archive has xvcShape (the negative control), it must succeed too; when
%   it has xvHand (S4a), its call must return 10, the sum of the data file.
%
%   Without this check, an archive that fails the same way alone and
%   sharing a worker would match its own reference, and its pair would
%   pass having tested nothing.

% Copyright 2026 The MathWorks, Inc.

    arguments
        archive (1,1) string
        outcomes (1,:) struct
        required (1,:) string
    end
    problems = strings(0, 1);
    if isempty(outcomes)
        problems(end + 1, 1) = "S1, " + archive + ": the reference has no outcomes.";
        return
    end
    got = dictionary([outcomes.step], [outcomes.outcome]);
    for r = required
        expect(r + " connect", @(t) t == "connected", "didn't connect");
        expect(r + " xvAdd ok", @(t) contains(t, """total"":5"), "didn't return 5");
        expect(r + " tools/list", @(t) contains(t, """name"":""xvAdd"""), "didn't list xvAdd");
        if any(endsWith([outcomes.step], " xvcShape"))
            expect(r + " xvcShape", @(t) ~startsWith(t, ["ERROR", "SKIPPED"]), "failed");
        end
        if any(endsWith([outcomes.step], " xvHand by URL, file"))
            % S4a: the hand-written wrapper sums the data file's 1:4.
            expect(r + " xvHand by URL, file", @(t) contains(t, """s"":10"), "didn't return 10");
        end
    end
    if numel(required) == 0
        problems(end + 1, 1) = "S1, " + archive + ": no revision is required, so the " + ...
            "reference proves nothing.";
    end

    function expect(step, isGood, what)
        if ~isKey(got, step)
            problems(end + 1, 1) = "S1, " + archive + ": " + step + " didn't run.";
        elseif ~isGood(got(step))
            problems(end + 1, 1) = "S1, " + archive + ": " + step + " " + what + ...
                ": " + got(step);
        end
    end
end
