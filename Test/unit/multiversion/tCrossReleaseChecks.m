classdef tCrossReleaseChecks < matlab.unittest.TestCase
% The cross-release test's checks (Test/integration/multiversion), on
% made-up outcomes, so each can be seen to fail for what it names. The
% integration test, tCrossRelease, needs an MPS instance and runs only in
% its own CI job; these run with the unit tests.

% Copyright 2026 The MathWorks, Inc.

    methods (TestClassSetup)
        function addHarness(test)
            root = string(prodserver.mcp.internal.packageFolder());
            test.applyFixture(matlab.unittest.fixtures.PathFixture( ...
                fullfile(root, "Test", "integration", "multiversion")));
        end
    end

    methods (Test)

        % C6 and C7

        function aRenamedBuildsOwnClassesPass(test)
            test.verifyEmpty(checkClasses("xvCurA", renamedClasses("1_7_1"), "1.7.1"));
        end

        function aPlainNamedClassInARenamedBuildIsC6(test)
            c = [renamedClasses("1_7_1"), "prodserver.mcp.metrics.Catalog"];
            p = checkClasses("xvCurA", c, "1.7.1");
            test.verifyEqual(p, "xvCurA: C6: loaded prodserver.mcp.metrics.Catalog, " + ...
                "which isn't in prodserver.mcp.internal.r1_7_1");
        end

        function anotherReleasesClassIsC6(test)
            c = [renamedClasses("1_7_1"), "prodserver.mcp.internal.r1_6_9.MCPConstants"];
            p = checkClasses("xvCurA", c, "1.7.1");
            test.verifyNumElements(p, 1);
            test.verifySubstring(p, "C6: loaded prodserver.mcp.internal.r1_6_9.MCPConstants");
        end

        function aPlainTreeSkipsC6(test)
            % A clone: the classes have their plain names, by design.
            test.verifyEmpty(checkClasses("xvCurA", "prodserver.mcp." + runtimeClasses(), "")); % renameClasses:ok
        end

        function moreClassesThanTheListPass(test)
            c = [renamedClasses("1_7_1"), "prodserver.mcp.internal.r1_7_1.Primitive"];
            test.verifyEmpty(checkClasses("xvCurA", c, "1.7.1"));
        end

        function aClassTheCallSetMissedIsC7(test)
            for release = ["1.7.1", ""]
                if release == ""
                    c = "prodserver.mcp." + runtimeClasses(); % renameClasses:ok
                else
                    c = renamedClasses("1_7_1");
                end
                c = c(~endsWith(c, [".io.uri.Kafka", ".logging.Log"]));
                p = checkClasses("xvCurA", c, release);
                test.verifyNumElements(p, 1, "release """ + release + """");
                test.verifySubstring(p, "C7: S2 and S3 never loaded io.uri.Kafka, logging.Log");
            end
        end

        % The MV-18 exception (knownDefect), on CI's R2027a lines

        function theDefectWhenTheEarlierLoadsSecondIsKnown(test)
            p = mv18Problems();
            [known, rest] = knownDefect(p, "xvCurA", "xvRelv1_6_0");
            test.verifyEqual(known, p);
            test.verifyEmpty(rest);
            test.verifySize(rest, [0, 1]);
        end

        function aProblemOfTheCurrentBuildStays(test)
            extra = step("S2 (xvCurA first) round 2, xvCurA", "ERROR x:y: something else");
            [known, rest] = knownDefect([mv18Problems(); extra], "xvCurA", "xvRelv1_6_0");
            test.verifyEqual(rest, extra);
            test.verifyNumElements(known, numel(mv18Problems()));
        end

        function theDefectInTheOtherOrderStays(test)
            % In S3 the earlier release loads first, so the defect can't be
            % the reason.
            extra = step("S3 (xvRelv1_6_0 first) round 1, xvRelv1_6_0", mv18Error());
            [~, rest] = knownDefect([mv18Problems(); extra], "xvCurA", "xvRelv1_6_0");
            test.verifyEqual(rest, extra);
        end

        function anotherErrorOfTheEarlierReleaseStays(test)
            extras = [step("S2 (xvCurA first) round 1, xvRelv1_6_0", "ERROR x:y: no such constant"); ...
                "S2 (xvCurA first), xvRelv1_6_0: the probe failed: ERROR x:y: no such constant"; ...
                "S2 (xvCurA first), xvRelv1_6_0: its call counter went 4"];
            [~, rest] = knownDefect([mv18Problems(); extras], "xvCurA", "xvRelv1_6_0");
            test.verifyEqual(rest, extras);
        end

        function aDefectNamedOnlyInExpectedStays(test)
            % Only the outcome got counts, not the reference's.
            p = "S2 (xvCurA first) round 1, xvRelv1_6_0: 2025-06-18 ping" + newline + ...
                "    expected " + mv18Error() + newline + "    got      {}";
            [known, rest] = knownDefect([mv18Problems(); p], "xvCurA", "xvRelv1_6_0");
            test.verifyEqual(rest, p);
            test.verifyNumElements(known, numel(mv18Problems()));
        end

        function withoutTheDefectNothingIsKnown(test)
            % Skipped steps and failed probes alone don't show the defect.
            p = mv18Problems();
            p = p(~contains(p, "meta.package"));
            [known, rest] = knownDefect(p, "xvCurA", "xvRelv1_6_0");
            test.verifyEmpty(known);
            test.verifyEqual(rest, p);
        end

        function theDefectInS4IsKnown(test)
            % S4 is S2 with redeploys: the earlier release loads second.
            p = replace(mv18Problems(), "S2 (", "S4 (");
            [known, rest] = knownDefect(p, "xvCurA", "xvRelv1_6_0");
            test.verifyEqual(known, p);
            test.verifyEmpty(rest);
        end

        function aRedeployProblemInS4Stays(test)
            extra = "S4 (xvCurA first), xvRelv1_6_0: its copy from before the " + ...
                "redeploy (x_3) still answered.";
            [~, rest] = knownDefect([mv18Problems(); extra], "xvCurA", "xvRelv1_6_0");
            test.verifyEqual(rest, extra);
        end

        function noProblemsGiveNone(test)
            [known, rest] = knownDefect(strings(0, 1), "xvCurA", "xvRelv1_6_0");
            test.verifyEmpty(known);
            test.verifyEmpty(rest);
        end

        % The MV-23 crash (knownCrash)

        function theScenariosWorkerAssertingInPathManagementIsKnown(test)
            d = writeDump(test, 17860, pathAssertion());
            [known, which] = knownCrash(d, [17860, 17861]);
            test.verifyTrue(known);
            test.verifyEqual(which, "matlab_crash_dump.17860-1");
        end

        function anotherProcesssDumpIsNotKnown(test)
            % A dump of a process that didn't serve the scenario.
            d = writeDump(test, 4242, pathAssertion());
            test.verifyFalse(knownCrash(d, 17860));
        end

        function anotherCrashIsNotKnown(test)
            d = writeDump(test, 17860, "Segmentation violation detected at ..." + newline + ...
                "[  0] libmwmcos_impl.so ...");
            test.verifyFalse(knownCrash(d, 17860));
        end

        function noDumpIsNotKnown(test)
            [known, which] = knownCrash(strings(0, 1), 17860);
            test.verifyFalse(known);
            test.verifyEmpty(which);
        end

        function anUnreadableDumpIsNotKnown(test)
            test.verifyFalse(knownCrash(fullfile(tempdir, "matlab_crash_dump.17860-9"), 17860));
        end

        function aDumpShowingSomethingElseIsReported(test)
            % A caller must not set a crash aside when another dump of the
            % scenario's processes shows something else (review, harness 2).
            known = writeDump(test, 100, pathAssertion());
            other = writeDump(test, 200, "Segmentation violation detected at ...");
            [isKnown, which, others] = knownCrash([known; other], [100, 200]);
            test.verifyTrue(isKnown);
            test.verifyEqual(which, "matlab_crash_dump.100-1");
            test.verifyEqual(others, "matlab_crash_dump.200-1");
        end

        function anUnreadableDumpOfTheScenarioIsReported(test)
            [~, ~, others] = knownCrash(fullfile(tempdir, "matlab_crash_dump.17860-9"), 17860);
            test.verifyEqual(others, "matlab_crash_dump.17860-9");
        end

        % Which releases MV-24 applies to (releaseIsBefore)

        function releasesCompareNumberByNumber(test)
            test.verifyTrue(releaseIsBefore("v1.6.0", "1.7.1"));
            test.verifyTrue(releaseIsBefore("v1.7.0", "1.7.1"));
            test.verifyTrue(releaseIsBefore("v1.9.9", "1.10.0"), "numbers, not text");
            test.verifyFalse(releaseIsBefore("v1.7.1", "1.7.1"));
            test.verifyFalse(releaseIsBefore("v1.8.0", "1.7.1"));
        end

        function aTagThatIsntAVersionIsntEarlier(test)
            for tag = ["main", "v1.7", "1.6.0-rc1", ""]
                test.verifyFalse(releaseIsBefore(tag, "1.7.1"), tag);
            end
        end

        % The MV-24 expectation (expectedCrash)

        function theEarlierReleasesFailuresAfterTheRedeploysAreSetAside(test)
            % Whatever their form: a crash and its one restart, an error, a
            % failed probe, and the count of its failed probes.
            s4 = "S4 (xvCurA first)";
            p = [s4 + " round 1, xvRelv1_6_0: before any redeploy"; ...
                s4 + " round 2, xvRelv1_6_0: the probe failed: '[]' is not a member"; ...
                s4 + " round 3, xvRelv1_6_0: the worker crashed during 2025-06-18 tools/list: ..."; ...
                s4 + " round 3, xvRelv1_6_0: 2026-07-28 xvTable" + newline + "    expected x"; ...
                s4 + ", xvRelv1_6_0: 1 of 3 probes failed or gave no process ID."; ...
                s4 + ", xvCurA: its call counter in copy /x/xvCurA_7 went 1, 2, 1; ..."; ...
                s4 + ": answered by 2 processes (1, 2), so the archives didn't share one worker."; ...
                s4 + ": a worker started or exited during the scenario:" + newline + "    ..."; ...
                s4 + ": class-system errors in main.log:" + newline + "    ..."];
            [verdict, kept, aside] = expectedCrash(s4, p, "xvRelv1_6_0", s4Moves(), ...
                struct("archive", "xvRelv1_6_0", "round", 3), s4Ran(3), 1);
            test.verifyEqual(verdict, "appeared");
            test.verifyEqual(kept, p([1, 9]));
            test.verifyEqual(aside, p(2:8));
        end

        function aSecondExitKeepsTheRestartsSigns(test)
            % Two exits: another crash happened, perhaps the current
            % build's, so the restart's signs count (review, harness 1).
            s4 = "S4 (xvCurA first)";
            p = [s4 + " round 3, xvRelv1_6_0: the worker crashed during ..."; ...
                s4 + ", xvCurA: its call counter in copy /x/xvCurA_7 went 1, 2, 1; ..."; ...
                s4 + ": answered by 3 processes (1, 2, 3), so the archives didn't share one worker."; ...
                s4 + ": a worker started or exited during the scenario:" + newline + "    ..."];
            [verdict, kept, aside] = expectedCrash(s4, p, "xvRelv1_6_0", s4Moves(), ...
                struct("archive", "xvRelv1_6_0", "round", 3), s4Ran(3), 2);
            test.verifyEqual(verdict, "appeared");
            test.verifyEqual(aside, p(1));
            test.verifyEqual(kept, p(2:4));
        end

        function theOtherChecksOfItsProbesStillCount(test)
            % Only the counts of its failed probes go with its failures:
            % its old copy still answering, or a wrong release, count
            % (review, harness 5).
            s4 = "S4 (xvCurA first)";
            p = [s4 + " round 3, xvRelv1_6_0: an error"; ...
                s4 + ", xvRelv1_6_0: its copy from before the redeploy (x_3) still answered."; ...
                s4 + ", xvRelv1_6_0: a probe reported release current, not v1.6.0."; ...
                s4 + ", xvRelv1_6_0: no probe succeeded, so nothing shows it shared the worker."];
            [verdict, kept, aside] = expectedCrash(s4, p, "xvRelv1_6_0", s4Moves(), ...
                struct("archive", {}, "round", {}), s4Ran(3), 0);
            test.verifyEqual(verdict, "appeared");
            test.verifyEqual(kept, p(2:3));
            test.verifyEqual(aside, p([1, 4]));
        end

        function theCurrentBuildsProblemsStillCount(test)
            s4 = "S4 (xvCurA first)";
            p = [s4 + " round 3, xvRelv1_6_0: an error"; ...
                s4 + " round 3, xvCurA: 2025-06-18 xvAdd ok" + newline + "    expected x"; ...
                s4 + ", xvCurA: the probe failed"];
            [verdict, kept, aside] = expectedCrash(s4, p, "xvRelv1_6_0", s4Moves(), ...
                struct("archive", {}, "round", {}), s4Ran(3), 0);
            test.verifyEqual(verdict, "appeared");
            test.verifyEqual(kept, p(2:3));
            test.verifyEqual(aside, p(1));
        end

        function aCrashOfTheCurrentBuildsRequestKeepsItsConsequences(test)
            % The restart's problems are set aside only if the earlier
            % release's request crashed the worker.
            s4 = "S4 (xvCurA first)";
            p = [s4 + " round 3, xvRelv1_6_0: an error"; ...
                s4 + ": answered by 2 processes (1, 2), so the archives didn't share one worker."];
            [~, kept] = expectedCrash(s4, p, "xvRelv1_6_0", s4Moves(), ...
                struct("archive", "xvCurA", "round", 3), s4Ran(3), 1);
            test.verifyEqual(kept, p(2));
        end

        function roundsAreReadAsNumbers(test)
            % Not a fixed range: round 12 is after the first move, round 1
            % before it.
            s4 = "S4 (xvCurA first)";
            p = [s4 + " round 12, xvRelv1_6_0: late"; ...
                s4 + " round 1, xvRelv1_6_0: early"];
            [verdict, kept, aside] = expectedCrash(s4, p, "xvRelv1_6_0", s4Moves(), ...
                struct("archive", {}, "round", {}), s4Ran(3), 0);
            test.verifyEqual(verdict, "appeared");
            test.verifyEqual(aside, p(1));
            test.verifyEqual(kept, p(2));
        end

        function workingAfterTheRedeploysIsMissing(test)
            % The trigger: MATLAB may have fixed it. Problems before the
            % first redeploy, or of the current build, don't hide it.
            s4 = "S4 (xvCurA first)";
            p = [s4 + " round 1, xvRelv1_6_0: before any redeploy"; ...
                s4 + " round 3, xvCurA: the current build's"];
            [verdict, kept] = expectedCrash(s4, p, "xvRelv1_6_0", s4Moves(), ...
                struct("archive", {}, "round", {}), s4Ran(3), 0);
            test.verifyEqual(verdict, "missing");
            test.verifyEqual(kept, p);
        end

        function aLineNamingItWithoutARoundDoesntDecide(test)
            % "1 of 3 probes failed" can come from round 1.
            s4 = "S4 (xvCurA first)";
            p = [s4 + " round 1, xvRelv1_6_0: the probe failed"; ...
                s4 + ", xvRelv1_6_0: 1 of 3 probes failed or gave no process ID."];
            verdict = expectedCrash(s4, p, "xvRelv1_6_0", s4Moves(), ...
                struct("archive", {}, "round", {}), s4Ran(3), 0);
            test.verifyEqual(verdict, "missing");
        end

        function aScenarioThatStoppedEarlyIsntMissing(test)
            % The earlier release made no request after a redeploy, so its
            % working shows nothing.
            verdict = expectedCrash("S4 (xvCurA first)", strings(0, 1), "xvRelv1_6_0", ...
                s4Moves(), struct("archive", {}, "round", {}), s4Ran(1), 0);
            test.verifyEqual(verdict, "other");
        end

        function aScenarioWithNoRedeployIsntMissing(test)
            verdict = expectedCrash("S2 (xvCurA first)", strings(0, 1), "xvRelv1_6_0", ...
                struct("archive", {}, "round", {}), struct("archive", {}, "round", {}), ...
                s4Ran(3), 0);
            test.verifyEqual(verdict, "other");
        end

        % The rules read what the checks write (review, robustness 1 and 2).
        % These build the rules' inputs by calling the checks, so rewording
        % a check's message fails here, not in the two-hour CI job.

        function theExpectedFailureReadsTheChecksOwnWords(test)
            s4 = "S4 (xvCurA first)";
            old = "xvRelv1_6_0";
            % 1.6.0's request crashes the worker in round 3: what the checks
            % then write about it, and about the restart.
            crashed = findCrashes(problemWhere(s4, 3, old), ...
                outcome("2025-06-18 tools/list", outcomeText(clientError(500, ""))));
            probeLine = problemWhere(s4, 3, old) + ": " + ...
                extractAfter(probeProblem(old, "ERROR x:y: no answer"), old + ": ");
            restart = checkProcesses(s4, [probe("A", 7, 1, "A_1"), probe("A", 8, 1, "A_1"), ...
                probe("B", 7, 1), probe("B", 8, 2)], releases());
            log = checkMainLog(s4, "Worker 1 exited unexpectedly with code 9" + newline + ...
                "Worker 2 started (replacing worker 1)");
            counts = checkProcesses(s4, [probe(old, 7, 1), failedProbe(old)], ...
                dictionary(old, "v1.6.0"));
            p = [crashed; probeLine; restart; log; counts];
            test.assertNotEmpty(restart, "the restart's signs");
            [verdict, kept, aside] = expectedCrash(s4, p, old, s4Moves(), ...
                struct("archive", old, "round", 3), s4Ran(3), 1);
            test.verifyEqual(verdict, "appeared");
            test.verifyEmpty(kept, strjoin(kept, newline));
            test.verifyEqual(sort(aside), sort(p));
        end

        function knownDefectReadsTheChecksOwnWords(test)
            s2 = "S2 (xvCurA first)";
            old = "xvRelv1_6_0";
            where = problemWhere(s2, 1, old);
            steps = checkOutcomes(where, outcome("2025-06-18 connect", "connected"), ...
                outcome("2025-06-18 connect", mv18Error()));
            probeLine = where + ": " + extractAfter(probeProblem(old, mv18Error()), old + ": ");
            counts = checkProcesses(s2, [failedProbe(old), failedProbe(old)], ...
                dictionary(old, "v1.6.0"));
            p = [steps; probeLine; counts];
            [known, rest] = knownDefect(p, "xvCurA", old);
            test.verifyEmpty(rest, strjoin(rest, newline));
            test.verifyEqual(sort(known), sort(p));
        end

        function locationsRoundTrip(test)
            where = problemWhere("S4 (xvCurA first)", 12, "xvRelv1_6_0");
            rounds = problemWhere("S4 (xvCurA first)", [], "xvRelv1_6_0", Lines=[ ...
                where + ": x"; "S4 (xvCurA first), xvRelv1_6_0: y"; ...
                problemWhere("S4 (xvCurA first)", 2, "xvCurA") + ": z"]);
            test.verifyEqual(rounds, [12; NaN; NaN]);
        end

        % C3

        function anEmptyBody500FromTheClientIsACrash(test)
            % The exact error the framework client raises when MPS answers a
            % dead worker's request: 500 with no body.
            e = clientError(500, "");
            problems = findCrashes("S2", outcome("2025-06-18 xvAdd ok", outcomeText(e)));
            test.verifyNumElements(problems, 1);
            test.verifySubstring(problems, "crashed during 2025-06-18 xvAdd ok");
        end

        function a500WithABodyIsNotACrash(test)
            e = clientError(500, "{""detail"":""an answer from the server""}");
            test.verifyEmpty(findCrashes("S2", outcome("step", outcomeText(e))));
        end

        function aBrokenPipeIsACrash(test)
            o = outcome("step", "ERROR MATLAB:webservices:Whatever: The pipe has been ended.");
            test.verifyNumElements(findCrashes("S2", o), 1);
        end

        function aToolErrorIsNotACrash(test)
            o = outcome("step", "ERROR prodserver:mcp:ToolError: Request tools/call ... tool error: x");
            test.verifyEmpty(findCrashes("S2", o));
        end

        % C5

        function aChangedOutcomeIsADifference(test)
            ref = [outcome("a", "1"), outcome("b", "2")];
            got = [outcome("a", "1"), outcome("b", "3")];
            problems = checkOutcomes("S2", ref, got);
            test.verifyNumElements(problems, 1);
            test.verifySubstring(problems, "got      3");
        end

        function aMissingAndAnExtraStepAreDifferences(test)
            ref = [outcome("a", "1"), outcome("b", "2")];
            got = [outcome("a", "1"), outcome("c", "2")];
            test.verifyNumElements(checkOutcomes("S2", ref, got), 2);
        end

        function equalOutcomesHaveNoDifferences(test)
            ref = [outcome("a", "1"), outcome("b", "2")];
            test.verifyEmpty(checkOutcomes("S2", ref, ref));
        end

        % The masking C5 relies on

        function maskingKeepsIdentifiersApart(test)
            % 24-character identifiers once masked to the same text.
            a = outcomeText(MException("x:FrameworkVersionConflict", "m"));
            b = outcomeText(MException("x:FrameworkVersionConflicx", "m"));
            test.verifyNotEqual(a, b);
        end

        function maskingHidesUUIDsAndSessionTokens(test)
            a = outcomeText(MException("x:y", "id 0c5e3b2a-1d2e-4f5a-9b8c-7d6e5f4a3b2c, " + ...
                "session v1.eyJjYXBhYmlsaXRpZXMiOnt9fQ.c2lnbmF0dXJl"));
            b = outcomeText(MException("x:y", "id 9a8b7c6d-5e4f-4a3b-8c2d-1e0f9a8b7c6d, " + ...
                "session v1.eyJjYXBhYmlsaXRpZXMiOnsiYSI6MX19.b3RoZXI"));
            test.verifyEqual(a, b);
        end

        % C1, C2 and the probes' facts

        function aSoundScenarioHasNoProcessProblems(test)
            p = [probe("A", 7, 1), probe("B", 7, 1), probe("A", 7, 2), probe("B", 7, 2)];
            test.verifyEmpty(checkProcesses("S2", p, releases(), 3));
        end

        function twoProcessesMeanNoSharedWorker(test)
            p = [probe("A", 7, 1), probe("B", 8, 1)];
            test.verifySubstring(join(checkProcesses("S2", p, releases()), newline), ...
                "answered by 2 processes");
        end

        function anArchiveWithNoGoodProbeProvesNothing(test)
            % The case C1 used to pass: one archive's probes all failed.
            bad = probe("B", NaN, NaN);
            bad.ok = false;
            p = [probe("A", 7, 1), bad, probe("A", 7, 2), bad];
            test.verifySubstring(join(checkProcesses("S2", p, releases()), newline), ...
                "B: no probe succeeded");
        end

        function aCounterThatDoesntStartAtOneMeansAStaleWorker(test)
            p = [probe("A", 7, 4), probe("B", 7, 1)];
            test.verifySubstring(join(checkProcesses("S2", p, releases()), newline), ...
                "A: its call counter went 4");
        end

        function aCounterThatFallsMeansARestart(test)
            p = [probe("A", 7, 1), probe("A", 7, 1), probe("B", 7, 1)];
            test.verifySubstring(join(checkProcesses("S2", p, releases()), newline), ...
                "went 1, 1");
        end

        function aRedeployedCopyCountsFromOne(test)
            % S4: a redeployed archive is a new copy, with its own counter.
            p = [probe("A", 7, 1, "A_2"), probe("B", 7, 1), probe("A", 7, 2, "A_2"), ...
                probe("A", 7, 1, "A_4"), probe("A", 7, 2, "A_4")];
            test.verifyEmpty(checkProcesses("S4", p, releases(), 3));
        end

        function aCounterThatFallsInOneCopyIsAProblem(test)
            p = [probe("A", 7, 1, "A_2"), probe("A", 7, 1, "A_4"), probe("A", 7, 1, "A_4"), ...
                probe("B", 7, 1)];
            test.verifySubstring(join(checkProcesses("S4", p, releases()), newline), ...
                "A: its call counter in copy A_4 went 1, 1");
        end

        function aReusedProcessMeansNoFreshWorker(test)
            p = [probe("A", 7, 1), probe("B", 7, 1)];
            test.verifySubstring(join(checkProcesses("S3", p, releases(), 7), newline), ...
                "also answered an earlier scenario");
        end

        function theWrongReleaseIsAProblem(test)
            p = [probe("A", 7, 1), probe("B", 7, 1)];
            p(2).release = "v1.4.0";
            test.verifySubstring(join(checkProcesses("S2", p, releases()), newline), ...
                "reported release v1.4.0, not v1.6.0");
        end

        function multiMCOSModeIsAProblem(test)
            p = [probe("A", 7, 1), probe("B", 7, 1)];
            p(1).multimcos = "1";
            test.verifySubstring(join(checkProcesses("S2", p, releases()), newline), ...
                "MW_MULTIMCOS_MODE is set");
        end

        function multiMCOSModeUnsetIsNotAProblem(test)
            % The fixture removes the variable.
            p = [probe("A", 7, 1), probe("B", 7, 1)];
            test.verifyEmpty(checkProcesses("S2", p, releases()));
        end

        function multiMCOSModeZeroIsAProblem(test)
            % Any value turns the mode on, 0 included (MV-17): the
            % negative control's archives stopped clashing with the mode at 0.
            for value = ["0", "false"]
                p = [probe("A", 7, 1), probe("B", 7, 1)];
                [p.multimcos] = deal(value);
                test.verifySubstring(join(checkProcesses("S2", p, releases()), newline), ...
                    "MW_MULTIMCOS_MODE is set", "MW_MULTIMCOS_MODE=" + value);
            end
        end

        function severalProblemsStayAColumn(test)
            % Several problems in one scenario once turned the list into a
            % row, and the next vertical concatenation errored.
            p = [probe("A", 7, 4), probe("B", 8, 1)];
            p(1).multimcos = "1";
            problems = checkProcesses("S2", p, releases());
            test.verifyGreaterThan(numel(problems), 2);
            test.verifySize(problems, [numel(problems), 1]);
            test.verifySize([problems; checkMainLog("S2", "")], [numel(problems) + 1, 1]);
        end

        % C4 and C8

        function anEmptyLogIsAProblem(test)
            test.verifySubstring(checkMainLog("S2", ""), "couldn't be checked");
        end

        function aWorkerStartAndAClassErrorAreTwoProblems(test)
            log = "line" + newline + "[information] Worker 1 started" + newline + ...
                "[error] MATLAB:class:InvalidEnum something";
            problems = checkMainLog("S2", log);
            test.verifySize(problems, [2, 1]);
        end

        function aQuietLogHasNoProblems(test)
            test.verifyEmpty(checkMainLog("S2", "[information] request handled"));
        end

        % The S1 reference

        function aWorkingReferenceIsAccepted(test)
            test.verifyEmpty(checkReference("A", goodReference(["2025-06-18", "2026-07-28"]), ...
                ["2025-06-18", "2026-07-28"]));
        end

        function aReferenceThatOnlyFailedIsRejected(test)
            % The vacuous case: every step errors the same way alone and shared.
            ref = goodReference("2025-06-18");
            for k = 1:numel(ref)
                ref(k).outcome = "ERROR x:y: always";
            end
            problems = checkReference("A", ref, "2025-06-18");
            test.verifyGreaterThanOrEqual(numel(problems), 3);
        end

        function aHandWrittenWrapperMustWork(test)
            % S4a: xvHand's call goes through a wrapper build rewrote, so
            % the reference must show it summing the data file.
            ref = goodReference("2025-06-18");
            ref(end + 1) = outcome("2025-06-18 xvHand by URL, file", ...
                "{""structuredContent"":{""s"":10}}");
            test.verifyEmpty(checkReference("A", ref, "2025-06-18"));
            ref(end).outcome = "ERROR MATLAB:undefinedVarOrClass: Unable to resolve the name.";
            problems = checkReference("A", ref, "2025-06-18");
            test.verifySubstring(join(problems, newline), "xvHand by URL, file didn't return 10");
        end

        function aMissingRevisionIsRejected(test)
            problems = checkReference("A", goodReference("2025-06-18"), ["2025-06-18", "2026-07-28"]);
            test.verifySubstring(join(problems, newline), "2026-07-28 connect didn't run");
        end

        % The call set

        function theMalformedRequestBuildsUnderEachRevision(test)
            % The 2026-07-28 client can't build a request with no method
            % (it reads the method for its Mcp-Method header), so the "no
            % method" step once failed in the client every time and never
            % reached the server (review N-1).
            for revision = ["2025-06-18", "2026-07-28"]
                client = prodserver.mcp.internal.r1_7_1.client.Adapter.create( ...
                    "http://localhost:9960/xvUnit" + erase(revision, "-") + "/mcp", protocol=revision);
                request = malformedRequest(client, struct("jsonrpc", "2.0"));
                body = string(char(request.Body.Payload));
                test.verifyFalse(contains(body, """method"""), revision + ": " + body);
                test.verifySubstring(body, """jsonrpc""", revision);
                if revision == "2026-07-28"
                    version = request.getFields("MCP-Protocol-Version");
                    test.verifyNotEmpty(version, "2026-07-28 needs its protocol header");
                end
            end
        end

        function theCallSetCoversEveryRevision(test)
            % A revision the framework adds must get a handshake in the call
            % set (review, robustness 14).
            plan = callSetPlan(["xvAdd", "xvProbe"]);
            served = prodserver.mcp.internal.r1_7_1.protocol.ProtocolRegistry.instance().supportedVersions();
            test.verifyEqual(sort(unique([plan.revision])), sort(reshape(string(served), 1, [])));
        end

        function theCallSetCoversSection6(test)
            % test-spec section 6, per revision.
            plan = callSetPlan(["xvAdd", "xvProbe", "xvFail", "xvTable", "xvSum"]);
            labels = [plan.label];
            for r = ["2025-06-18", "2026-07-28"]
                for step = ["connect", "tools/list", "resources/list", "resources/read listed", ...
                        "xvAdd ok", "xvAdd missing argument", "xvAdd unknown argument", ...
                        "unknown tool", "xvFail raises", "xvTable", "xvSum by URL, json", ...
                        "no method"]
                    test.verifyTrue(ismember(r + " " + step, labels), r + " " + step);
                end
            end
            test.verifyTrue(ismember("2025-06-18 initialize", labels));
            test.verifyFalse(any(contains(labels, "xvHand")), "Only an archive with xvHand calls it");
            plan = callSetPlan(["xvAdd", "xvHand"]);
            labels = [plan.label];
            for r = ["2025-06-18", "2026-07-28"]
                test.verifyTrue(ismember(r + " xvHand by URL, file", labels), r + " xvHand");
            end
            test.verifyTrue(ismember("2026-07-28 server/discover", labels));
        end
    end
end

function e = clientError(status, body)
% The MException requireSuccess raises for a response with STATUS and BODY.
    % As tRequireSuccess builds them: StatusCode is read-only once made.
    code = matlab.net.http.StatusCode(status);
    if strlength(body) > 0
        r = matlab.net.http.ResponseMessage(code, [], matlab.net.http.MessageBody(char(body)));
    else
        r = matlab.net.http.ResponseMessage(code);
    end
    e = [];
    try
        prodserver.mcp.internal.requireSuccess(r, "http://localhost:9960/xv/mcp", ...
            request="tools/call");
    catch e
    end
    assert(~isempty(e), "requireSuccess didn't raise for status %d.", status);
end

function d = writeDump(test, pid, text)
% A crash dump of process PID, in a temporary folder.
    folder = string(test.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder);
    d = fullfile(folder, "matlab_crash_dump." + pid + "-1");
    writelines(text, d);
end

function t = pathAssertion()
% The assertion's lines, as the report of 2026-11-04 quotes them.
    t = "Assertion in const MathWorks::PathManagement::IPathEntryPtr* " + ...
        "MathWorks::PathManagement::Path::GetMainEntryPtrForEntry(const " + ...
        "MathWorks::PathManagement::IPathEntry&) const at src/Path.cpp line 693:" + newline + ...
        "cacheItem != nullptr" + newline + ...
        "Interpreter 2 : Executing request: runtime/initializeIqm.cpp";
end

function p = failedProbe(archive)
% A probe of ARCHIVE that didn't answer.
    p = probe(archive, NaN, NaN);
    p.ok = false;
end

function m = s4Moves()
% S4's moves: xvCurA deployed over itself before round 2, xvRelv1_6_0
% removed and deployed again before round 3.
    m = struct("archive", {"xvCurA", "xvRelv1_6_0"}, "round", {2, 3});
end

function r = s4Ran(rounds)
% Both archives made requests in rounds 1 to ROUNDS.
    r = struct("archive", {}, "round", {});
    for k = 1:rounds
        r(end + 1) = struct("archive", "xvCurA", "round", k); %#ok<AGROW>
        r(end + 1) = struct("archive", "xvRelv1_6_0", "round", k); %#ok<AGROW>
    end
end

function o = outcome(step, text)
    o = struct("step", string(step), "outcome", string(text));
end

function p = probe(archive, pid, count, copy)
    if nargin < 4
        copy = archive + "_1";
    end
    % A is the current build; any other archive is 1.6.0.
    release = "v1.6.0";
    if archive == "A"
        release = "current";
    end
    p = struct("archive", string(archive), "ok", true, "pid", pid, "count", count, ...
        "release", release, "multimcos", "", "ctfroot", string(copy));
end

function r = releases()
    r = dictionary(["A", "B"], ["current", "v1.6.0"]);
end

function ref = goodReference(revisions)
    ref = struct("step", {}, "outcome", {});
    for r = revisions
        ref(end + 1) = outcome(r + " connect", "connected"); %#ok<AGROW>
        ref(end + 1) = outcome(r + " tools/list", "{""tools"":[{""name"":""xvAdd""}]}"); %#ok<AGROW>
        ref(end + 1) = outcome(r + " xvAdd ok", "{""structuredContent"":{""total"":5}}"); %#ok<AGROW>
    end
end

function e = mv18Error()
    e = "ERROR prodserver:mcp:JsonRpcError: Request initialize to " + ...
        "http://localhost:46483/xvRelv1_6_0/mcp generated JSON-RPC protocol error: " + ...
        "ProtocolRegistry:218 : Unable to resolve the name 'meta.package.fromName'. (code -32603).";
end

function p = step(where, got)
    p = where + ": 2025-06-18 connect" + newline + "    expected connected" + newline + ...
        "    got      " + got;
end

function p = mv18Problems()
% The kinds of problem the renamed copy's pair with 1.6.0 had in CI
% (R2027a, 7029b36), all from S2 and the 1.6.0 archive.
    s2 = "S2 (xvCurA first)";
    p = [s2 + ", xvRelv1_6_0: the probe failed: " + mv18Error(); ...
        s2 + ", xvRelv1_6_0: 3 of 3 probes failed or gave no process ID."; ...
        s2 + ", xvRelv1_6_0: no probe succeeded, so nothing shows it shared the worker."; ...
        step(s2 + " round 1, xvRelv1_6_0", mv18Error()); ...
        step(s2 + " round 1, xvRelv1_6_0", "SKIPPED: 2025-06-18 didn't connect"); ...
        step(s2 + " round 3, xvRelv1_6_0", "SKIPPED: no resource listed (prodserver:mcp:JsonRpcError)")];
end

function c = renamedClasses(tag)
%renamedClasses The runtime classes, renamed for the release TAG ("1_7_1").
    c = prodserver.mcp.internal.releaseNamespace(replace(tag, "_", ".")) + "." + runtimeClasses();
end
