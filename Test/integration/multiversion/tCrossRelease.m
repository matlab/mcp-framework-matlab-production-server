classdef tCrossRelease < matlab.unittest.TestCase
% Archives built with different framework releases, in one MPS worker. The
% specification is MCPInternal/multi-version/test-spec.md; the scenario and
% check names (S1, C5, ...) are its names. The checks themselves are
% function files beside this one, unit-tested by tCrossReleaseChecks.
%
% The class starts its own instance (CrossReleaseServer): one worker, no
% timed restarts, MW_MULTIMCOS_MODE cleared. It builds, all through
% prodserver.mcp.build and the same MCP call set:
%   - two copies of the current tree's test archive, xvCurA and xvCurB;
%   - one archive per earlier release, from its tag (releaseSource), listed
%     in MW_MCP_XV_RELEASES (comma-separated tags; default v1.6.0; "none"
%     for no earlier release), read from the git repository MW_MCP_XV_GIT
%     (default: this tree, which must then be a clone);
%   - the negative control, xvcA and xvcB: the current framework plus xvc.*
%     classes whose shapes differ (writeControlClasses, variants A and B).
%
% For each pair:
%   S1  each archive alone in a fresh worker: its reference outcomes, which
%       must show it working (checkReference), and a sound probe;
%   S2  both archives in one fresh worker, A first, Rounds rounds, the two
%       call sets interleaved one call at a time;
%   S3  the same with B first.
%   S4  S2 again, with A deployed again over itself before round 2, and B
%       removed and deployed again before round 3, in the running worker.
%       Each comes back as a new copy (<archive>_<n>) with a new counter,
%       and must answer as in S1. Not for the control.
% The current build's archives also hold xvHand, whose hand-written
% wrapper names framework classes by their plain names (S4a): build
% rewrites its copy, in a renamed copy, and S1's reference requires its
% call to work. Every release's generated wrapper for xvSum loads the
% plain-named classes of those names, so S2 and S3 with an earlier release
% run it with them loaded first, in both orders.
% Checks: C1 and C2 (checkProcesses), C3 (findCrashes), C4 and C8
% (checkMainLog), C5 (checkOutcomes), C6 and C7 (checkClasses, for the
% current build; C6 only in a copy renameClasses wrote).
%   S5  xvCurA and xvDevB, a second development build of this tree with
%       another identity, in one worker, in each order: the second gets
%       FrameworkVersionConflict from the worker guard, and the first keeps
%       working in the same process (C9). Not in a renamed copy, whose
%       builds are its release.
%   S4b xvCurB, rebuilt as another development build, deployed over itself
%       in a worker that ran both xvCurA and xvCurB. Replacing an archive
%       makes the worker load the framework classes again, from whichever
%       archive uses them next (implementation plan, MV-21), so either
%       archive may be the one refused: one works and the other gets
%       FrameworkVersionConflict, in the same process. Not in a renamed
%       copy.
%   S4c xvCurA and xvCurB, one build, in one worker, xvCurA first; then
%       xvCurA removed. Errors naming an enumeration in xvCurB's next call
%       set, and steps skipped after them, are logged as a known gap
%       (MV-23: the worker can't clear classes whose files went with the
%       removed archive); anything else counts. Its call set after that must
%       answer as alone, in the same worker. Then xvCurA is deployed
%       again, and its new copy must answer as alone too.
%
% main.log is checked from where each scenario starts (logSince): a log
% that was rotated or replaced meanwhile, or that never shows a worker
% starting (a change in MPS's wording would hide every restart), is a
% problem.
%
% Deploying in a running worker can crash it, in MCOS's path management,
% whatever the archives (MV-23). When a worker exits, the test saves the
% instance's logs and any crash dumps under MW_MCP_XV_EVIDENCE, if set. A
% scenario that deploys (S4, S4c) and crashed so runs again, up to
% CrashAttempts times in all, logging what the discarded attempt found.
% That needs the dumps to account for every exit: one showing the
% assertion per exit, and none of the scenario's processes showing
% anything else (knownCrash). If every attempt crashes so, the scenario
% fails, as never tested. Any other crash is a failure.
%
% Set MW_MCP_XV_KNOWN_CRASH to MV-24 to require, in each pair with a
% release before EnumsSavedBefore, that release to fail after S4's
% redeploys, as a release that saves enumerations does (expectedCrash): a
% crash on Linux R2027a; on R2026b a crash, errors loading its definitions,
% or members shown as "[]". Its problems from the first redeploy on are set
% aside, with what a crash of its request causes; the current build's still
% count. If it worked after the redeploys, the pair fails, saying MATLAB may
% have fixed it.
%
% Set MW_MCP_XV_KNOWN_DEFECT to MV-18 to have the pairs with earlier
% releases set aside what R2027a's alias defect explains (knownDefect).
% Any other value of either variable is an error: a typo would otherwise
% switch its rule off without a word.
%
% Set MW_MCP_XV_REPORT to a file name to have each pair's report appended
% there.

% Copyright 2026 The MathWorks, Inc.

    properties (TestParameter)
        Release = tCrossRelease.releases()
    end

    properties (Access = private)
        Server
        DataFile (1,1) string = ""
        Tools = dictionary(string.empty, cell.empty)       % archive -> tools
        Releases = dictionary(string.empty, string.empty)  % archive -> release literal
        Required = dictionary(string.empty, cell.empty)    % archive -> revisions it must serve
        Names = dictionary(string.empty, string.empty)     % tag -> archive
        Dropped = strings(0, 1)                            % tools releases couldn't build
        Renamed (1,1) string = ""                          % the release this tree was renamed for, or ""
        Ctfs = dictionary(string.empty, string.empty)      % archive -> .ctf file
        UpgradeCtf (1,1) string = ""                       % xvCurB as another development build (S4b)
        Pids (1,:) double = []                             % worker processes a pair has used so far
    end

    properties (Constant, Access = private)
        Rounds = 3                    % rounds per shared-worker scenario
        CrashAttempts = 3             % attempts at a scenario that deploys, for MV-23
        EnumsSavedBefore = "1.7.1"    % releases before it save enumerations (MV-24)
        OtherBuild = "dev-xvtest"     % the identity of a second development build (S5, S4b)
        Conflict = "FrameworkVersionConflict"   % the worker guard's error.data.code
    end

    methods (Static)
        function r = releases()
            tags = strtrim(split(string(getenv("MW_MCP_XV_RELEASES")), ","));
            tags = tags(strlength(tags) > 0);
            if isempty(tags)
                tags = "v1.6.0";
            end
            r = cellstr(tags)';
        end
    end

    methods (TestClassSetup)
        function buildAndDeploy(test)
            for v = {["MW_MCP_XV_KNOWN_CRASH", "MV-24"], ["MW_MCP_XV_KNOWN_DEFECT", "MV-18"]}
                value = string(getenv(v{1}(1)));
                if value ~= "" && value ~= v{1}(2)
                    error("xv:Setting", "%s is ""%s"", but the only rule it can name is %s.", ...
                        v{1}(1), value, v{1}(2));
                end
            end
            % A copy renameClasses wrote has no plain-named MCPConstants.
            % There, C6 checks the current build's classes carry its release.
            plain = "prodserver.mcp" + ".MCPConstants"; % renameClasses:ok
            if exist(plain, "class") ~= 8
                test.Renamed = prodserver.mcp.internal.r1_7_1.MCPConstants.ServerVersion;
            elseif getenv("MW_MCP_EXPECT_RENAMED") == "1"
                % CI's renamed-copy steps: a renaming that left MCPConstants
                % plain would otherwise turn C6 off and skip S5's reason.
                error("xv:NotRenamed", "MW_MCP_EXPECT_RENAMED is set, but this copy " + ...
                    "has the plain-named %s: the renaming didn't move it.", plain);
            end
            here = fileparts(mfilename("fullpath"));
            % A trailing separator would escape a closing quote.
            repo = regexprep(string(prodserver.mcp.internal.packageFolder()), "[\\/]+$", "");
            work = string(test.applyFixture( ...
                matlab.unittest.fixtures.TemporaryFolderFixture).Folder);
            test.applyFixture(matlab.unittest.fixtures.PathFixture(here));
            out = fullfile(work, "out");
            % Every revision the framework serves: the call set covers each
            % (tCrossReleaseChecks checks it does).
            every = prodserver.mcp.internal.r1_7_1.protocol.ProtocolRegistry.instance().supportedVersions();
            ctfs = strings(1, 0);
            for name = ["xvCurA", "xvCurB"]
                ctfs(end + 1) = build(test, repo, name, out, "current", every); %#ok<AGROW>
            end
            if test.Renamed == ""
                % S5: a second development build, from the same tree but
                % with another identity, as one from other source has.
                % A renamed copy's builds are its release, so it has none.
                ctfs(end + 1) = build(test, repo, "xvDevB", out, "current", every, ...
                    frameworkIdentity=test.OtherBuild);
                % S4b: xvCurB again, as that other build. Not deployed here,
                % nor through build(), which would replace xvCurB's record:
                % the test deploys it over xvCurB.
                test.UpgradeCtf = buildCrossReleaseArchive(repo, "xvCurB", ...
                    fullfile(out, "upgrade"), "current", frameworkIdentity=test.OtherBuild);
            end
            for v = ["A", "B"]
                % The control's classes are generated, never kept in the
                % repository: two definitions of one class on the path crash
                % MATLAB R2027a (see writeControlClasses).
                classes = fullfile(out, "xvc" + v + "_classes");
                writeControlClasses(classes, v);
                ctfs(end + 1) = build(test, repo, "xvc" + v, out, "current", every, ...
                    extra=[classes, fullfile(here, "control")], extraTools="xvcShape"); %#ok<AGROW>
            end
            for tag = string(tCrossRelease.releases())
                if tag == "none"
                    continue
                end
                name = "xvRel" + regexprep(tag, "[^A-Za-z0-9]", "_");
                if isKey(test.Tools, name)
                    error("xv:Releases", "Tag %s gives the archive name %s, which another tag already has.", ...
                        tag, name);
                end
                % A staged (renamed) copy has no .git: MW_MCP_XV_GIT names the
                % repository whose tags to read.
                gitRepo = string(getenv("MW_MCP_XV_GIT"));
                if gitRepo == ""
                    gitRepo = repo;
                end
                folder = releaseSource(gitRepo, tag, fullfile(work, "src"));
                % An earlier release must serve at least 2025-06-18.
                ctfs(end + 1) = build(test, folder, name, out, tag, "2025-06-18"); %#ok<AGROW>
                test.Names(tag) = name;
            end
            if ~isempty(test.Dropped)
                test.log(matlab.unittest.Verbosity.Terse, "Tools dropped from earlier " + ...
                    "releases' archives:" + newline + strjoin("    " + test.Dropped, newline));
            end
            test.DataFile = fullfile(work, "xvdata.mat");
            x = [1 2 3 4];
            save(test.DataFile, "x");
            test.Server = test.applyFixture(CrossReleaseServer);
            for ctf = ctfs
                test.Server.deploy(ctf);
            end
        end
    end

    methods (Test)

        function twoCopiesOfOneBuildAgree(test)
            % No false alarm: two archives built from one tree have the same
            % classes, so sharing a worker changes nothing.
            report = comparePair(test, "xvCurA", "xvCurB", redeploy=true);
            test.verifyEmpty(report.problems, strjoin(report.problems, newline));
        end

        function theNegativeControlIsCaught(test)
            % Two builds whose classes differ in shape must clash, in both
            % load orders, and the harness must see it through the MCP path
            % the pair tests use (test-spec section 8). They must still have
            % shared one fresh worker. If this fails, the run proves
            % nothing: the archives didn't share a worker, the checks can't
            % see a clash, or the platform changed (for example, a release
            % that turns MW_MULTIMCOS_MODE on by default).
            report = comparePair(test, "xvcA", "xvcB");
            test.assertEmpty(report.referenceProblems, strjoin(report.referenceProblems, newline));
            sharing = report.processProblems(~contains(report.processProblems, ...
                ["the worker crashed", "class-system errors"]));
            test.verifyEmpty(sharing, strjoin(sharing, newline));
            for s = ["S2", "S3"]
                test.verifyTrue(any(startsWith(report.evidence, s)), ...
                    "The control's archives didn't clash in " + s + ".");
            end
        end

        function twoDevelopmentBuildsAreRefused(test)
            % S5 and C9: two plain-named builds of different source in one
            % worker. The second to run gets FrameworkVersionConflict, in
            % either order, from the worker guard; the first keeps working,
            % in the same process, so nothing crashed or restarted.
            assumePlainNamed(test);
            current = pingBuild(test, "xvCurA");
            builds = dictionary(["xvCurA", "xvDevB"], [current, test.OtherBuild]);
            for order = {["xvCurA", "xvDevB"], ["xvDevB", "xvCurA"]}
                o = order{1};
                label = "S5 (" + o(1) + " first)";
                mark = restartFresh(test, o);
                [first, ~, e] = probe(test, o(1));
                test.verifyTrue(first.ok, label + ": " + strjoin(e, newline));
                [second, ~, e] = probe(test, o(2));
                test.verifyFalse(second.ok, label + ": the second build wasn't refused.");
                if ~second.ok
                    verifyRefused(test, e, o(2), label);
                    % It names the build that loaded the classes first.
                    test.verifySubstring(e, builds(o(1)), label);
                end
                [again, ~, e] = probe(test, o(1));
                test.verifyTrue(again.ok, label + ", again: " + strjoin(e, newline));
                if first.ok && again.ok
                    test.verifyEqual(again.pid, first.pid, label + ": the worker restarted.");
                    test.verifyEqual(again.count, first.count + 1, label + ": the counter.");
                end
                problems = logSince(test, label, mark, [first.pid, again.pid]);
                test.verifyEmpty(problems, strjoin(problems, newline));
            end

            % Each names its build in its ping answer and in discovery, and
            % deploy, which reads discovery, warns about putting xvDevB
            % beside xvCurA (MV-29).
            test.verifyTrue(prodserver.mcp.internal.developmentIdentity(Is=current), current);
            test.verifyEqual(pingBuild(test, "xvDevB"), test.OtherBuild);
            listed = jsondecode(webread(test.Server.Url + "/api/discovery", ...
                weboptions(ContentType="text"))).archives;
            found = prodserver.mcp.internal.discoveryArchives(listed);
            named = dictionary([found.name], arrayfun(@(a) ...
                prodserver.mcp.internal.frameworkIdentityHelp(Help=a.help), found));
            test.verifyEqual(named("xvCurA"), current, "discovery names xvCurA's build");
            test.verifyEqual(named("xvDevB"), test.OtherBuild, "discovery names xvDevB's build");
            test.verifyWarning(@() prodserver.mcp.deploy(test.Ctfs("xvDevB"), ...
                test.Server.Url, verify=false), "prodserver:mcp:FrameworkVersionConflict");
        end

        function anUpgradeInAWarmWorkerIsRefused(test)
            % S4b: xvCurB rebuilt from other source and deployed over itself,
            % without a restart, in a worker that ran xvCurA and xvCurB. The
            % worker loads the framework classes again from whichever
            % archive uses them next (MV-21), so either may be refused. One
            % works; the other gets FrameworkVersionConflict; nothing
            % crashes or restarts.
            assumePlainNamed(test);
            label = "S4b";
            names = ["xvCurA", "xvCurB"];
            mark = restartFresh(test, names);
            before = strings(1, 0);
            for name = names
                [p, ~, e] = probe(test, name);
                test.assertTrue(p.ok, label + ", before: " + strjoin(e, newline));
                before(end + 1) = p.ctfroot; %#ok<AGROW>
                pid = p.pid;
            end

            % Later tests expect xvCurB as it was built.
            test.addTeardown(@() test.Server.deploy(test.Ctfs("xvCurB")));
            test.Server.deploy(test.UpgradeCtf);
            wait = 120;
            test.assertTrue(waitUntil(@() pingBuild(test, "xvCurB") == test.OtherBuild, wait), ...
                label + ": xvCurB's ping didn't name " + test.OtherBuild + " within " + ...
                wait + " seconds of the upload.");

            ok = false(1, 2);
            for j = 1:2
                [p, ~, e] = probe(test, names(j));
                ok(j) = p.ok;
                if p.ok
                    test.verifyEqual(p.pid, pid, label + ", " + names(j) + ": the worker restarted.");
                    if names(j) == "xvCurB"
                        test.verifyNotEqual(p.ctfroot, before(2), label + ": xvCurB's old copy answered.");
                    end
                else
                    verifyRefused(test, e, names(j), label + ", " + names(j));
                end
            end
            test.verifyEqual(nnz(ok), 1, label + ": one archive must work and the " + ...
                "other be refused; " + nnz(ok) + " worked.");
            problems = logSince(test, label, mark, pid);
            test.verifyEmpty(problems, strjoin(problems, newline));
        end

        function removingTheFirstArchiveLeavesTheOtherWorking(test)
            % S4c: two archives of one build in one worker. xvCurA runs
            % first, so the worker loads the framework classes from its
            % files, and xvCurB uses them. Then xvCurA is removed. MATLAB
            % R2027a can't clear classes whose files are gone, so xvCurB's
            % next requests may fail (MV-23). Renaming doesn't change this:
            % both archives' classes have the same names. Errors naming an
            % enumeration, and steps skipped after them, are logged as the
            % known gap, not failed; a wrong value or other error counts.
            % Everything else must hold: before the removal and once more
            % after it, xvCurB answers as alone, in the same worker, with no
            % crash. Last, xvCurA is deployed again, and its new copy, which
            % loads its definitions afresh while the enumerations are still
            % tied to the removed copy, must answer as alone too: the
            % sequence that crashed 1.6.0 in S4 on R2027a (MV-23).
            a = "xvCurA";
            b = "xvCurB";
            label = "S4c";
            ref = dictionary(string.empty, cell.empty);
            for name = [a, b]
                restartFresh(test, [a, b]);
                outcomes = runCallSet(test.Server.Url, name, test.Tools{name}, test.DataFile);
                refProblems = checkReference(name, outcomes, test.Required{name});
                test.assertEmpty(refProblems, strjoin(refProblems, newline));
                ref(name) = {outcomes};
            end
            test.addTeardown(@() test.Server.deploy(test.Ctfs(a)));
            [result, crash] = untilNoKnownCrash(test, label, ...
                @(attempt) removeFirstArchive(test, label, a, b, ref, attempt));
            if crash ~= ""
                % Not intermittent any more: S4c was never tested.
                test.verifyFail(label + ": every attempt crashed in MCOS's path " + ...
                    "management (MV-23), so S4c was never tested.");
                return
            end
            if isempty(result.gap)
                test.log(matlab.unittest.Verbosity.Terse, label + ": removing " + a + ...
                    " didn't affect " + b + ".");
            else
                test.log(matlab.unittest.Verbosity.Terse, label + ": after " + a + ...
                    " was removed, the known gap (MV-23):" + ...
                    newline + strjoin(result.gap, newline));
            end
            test.verifyEmpty(result.problems, strjoin(result.problems, newline));
        end

        function shareAWorkerWithAnEarlierRelease(test, Release)
            % The goal: the current build and an earlier release, in one
            % worker, in either load order, behave as each does alone.
            test.assumeNotEqual(string(Release), "none", "No earlier release was requested.");
            earlier = test.Names(string(Release));
            expect = "";
            if string(getenv("MW_MCP_XV_KNOWN_CRASH")) == "MV-24" && ...
                    releaseIsBefore(string(Release), test.EnumsSavedBefore)
                % A release that saves enumerations fails after S4's
                % redeploys, every time so far, in a form that depends on
                % the platform. Required, so that a fix shows.
                expect = earlier;
            end
            report = comparePair(test, "xvCurA", earlier, redeploy=true, expectCrash=expect);
            problems = report.problems;
            if report.expectedCrash == "missing"
                problems(end + 1, 1) = "S4: MV-24 didn't appear: " + earlier + " worked " + ...
                    "after the redeploys. MATLAB may have fixed it: remove " + ...
                    "MW_MCP_XV_KNOWN_CRASH, and revisit the advice to users " + ...
                    "(implementation plan MV-24).";
            end
            if string(getenv("MW_MCP_XV_KNOWN_DEFECT")) == "MV-18"
                % R2027a without g4517826: the earlier release fails on its
                % own meta.package call when it loads second. Everything
                % else must still agree.
                [known, problems] = knownDefect(problems, "xvCurA", earlier);
                if isempty(known)
                    test.log(matlab.unittest.Verbosity.Terse, "MV-18 didn't appear: " + ...
                        "this MATLAB may have g4517826, and MW_MCP_XV_KNOWN_DEFECT can go.");
                else
                    test.log(matlab.unittest.Verbosity.Terse, numel(known) + ...
                        " problems set aside as MV-18 (the earlier release, loaded second, " + ...
                        "failing at meta.package.fromName).");
                end
            end
            test.verifyEmpty(problems, strjoin(problems, newline));
        end
    end

    methods (Access = private)

        function ctf = build(test, framework, name, out, release, required, opts)
            % Build archive NAME and record what the scenarios need of it.
            arguments
                test
                framework (1,1) string
                name (1,1) string
                out (1,1) string
                release (1,1) string
                required (1,:) string
                opts.extra (1,:) string = string.empty
                opts.extraTools (1,:) string = string.empty
                opts.frameworkIdentity (1,1) string = ""
            end
            [ctf, tools, dropped] = buildCrossReleaseArchive(framework, name, out, release, ...
                extra=opts.extra, extraTools=opts.extraTools, frameworkIdentity=opts.frameworkIdentity);
            test.Tools(name) = {tools};
            test.Ctfs(name) = ctf;
            test.Releases(name) = release;
            test.Required(name) = {required};
            test.Dropped = [test.Dropped; name + ": " + dropped(:)];
        end

        function report = comparePair(test, a, b, opts)
            % S1, S2 and S3 for archives A and B, with every problem found;
            % with redeploy=true, S4 too.
            arguments
                test
                a (1,1) string
                b (1,1) string
                opts.redeploy (1,1) logical = false
                % The earlier archive expected to fail in S4 (MV-24), or "".
                opts.expectCrash (1,1) string = ""
            end
            report.expectedCrash = "";           % expectedCrash's verdict for S4
            report.processProblems = strings(0, 1);
            report.differences = strings(0, 1);
            report.evidence = strings(0, 1);     % C3, C5 and C8 findings: a clash's signs
            report.setAside = strings(0, 1);     % what MV-24's expected failure set aside
            report.classes = strings(1, 0);
            test.Pids = [];
            [ref, report.referenceProblems] = references(test, a, b);
            if isempty(report.referenceProblems)
                loaded = dictionary([a, b], {strings(1, 0), strings(1, 0)});
                for s = scenarios(test, a, b, opts.redeploy)
                    if isempty(s.between)
                        scenario = runScenario(test, s.label, s.order, ref, s.between);
                    else
                        % Deploying in a running worker can crash it in
                        % MCOS's path management, whatever the archives
                        % (MV-23): such an attempt runs again.
                        [scenario, crash] = untilNoKnownCrash(test, s.label, ...
                            @(~) scenarioAttempt(test, s.label, s.order, ref, s.between));
                        if crash ~= ""
                            % Not intermittent any more: it was never tested.
                            report.processProblems(end + 1, 1) = s.label + ": every " + ...
                                "attempt crashed in MCOS's path management (MV-23), so it " + ...
                                "was never tested.";
                            continue
                        end
                        if opts.expectCrash ~= ""
                            [scenario, aside] = setAsideExpected(test, s.label, scenario, ...
                                opts.expectCrash);
                            report.expectedCrash = aside.verdict;
                            report.setAside = [report.setAside; aside.lines];
                        end
                    end
                    report.processProblems = [report.processProblems; scenario.processProblems];
                    report.differences = [report.differences; scenario.differences];
                    report.evidence = [report.evidence; scenario.evidence];
                    for name = [a, b]
                        loaded(name) = {union(loaded{name}, scenario.classes{name})};
                    end
                end
                report.classes = loaded{a};
                for name = [a, b]                                        % C6, C7
                    if test.Releases(name) == "current"
                        report.processProblems = [report.processProblems; ...
                            checkClasses(name, loaded{name}, test.Renamed)];
                    end
                end
            end
            report.problems = [report.referenceProblems; report.processProblems; report.differences];
            writeReport(a, b, report, test.Dropped);
        end

        function [ref, problems] = references(test, a, b)
            % S1: each archive alone in a fresh worker. REF maps each to its
            % outcomes; PROBLEMS are why they're no good to compare with.
            ref = dictionary(string.empty, cell.empty);
            problems = strings(0, 1);
            for name = [a, b]
                restartFresh(test, [a, b]);
                outcomes = runCallSet(test.Server.Url, name, test.Tools{name}, test.DataFile);
                [p, ~, perr] = probe(test, name);
                ref(name) = {outcomes};
                problems = [problems; ...
                    checkReference(name, outcomes, test.Required{name}); ...
                    findCrashes("S1, " + name, outcomes); perr; ...
                    checkProcesses("S1, " + name, p, test.Releases, test.Pids)]; %#ok<AGROW>
                if p.ok
                    test.Pids(end + 1) = p.pid;
                end
            end
        end

        function list = scenarios(test, a, b, redeploy)
            % The shared-worker scenarios of a pair: S2 and S3, and with
            % REDEPLOY, S4: S2 again, with A replaced while the worker runs,
            % then B removed and deployed again.
            list = struct("label", {"S2 (" + a + " first)", "S3 (" + b + " first)"}, ...
                "order", {[a, b], [b, a]}, "between", {{}, {}});
            if redeploy
                list(end + 1) = struct("label", "S4 (" + a + " first)", "order", [a, b], ...
                    "between", {{@(probes) hotRedeploy(test, a, probes), ...
                    @(probes) undeployAndDeploy(test, b, probes)}});
            end
        end

        function [scenario, crash, found] = scenarioAttempt(test, label, order, ref, between)
            % One attempt at a scenario that deploys, as untilNoKnownCrash
            % takes it: the scenario, its MV-23 crash, and its problems.
            scenario = runScenario(test, label, order, ref, between);
            crash = scenario.crash;
            found = [scenario.processProblems; scenario.differences];
        end

        function [scenario, aside] = setAsideExpected(test, label, scenario, earlier)
            % MV-24: EARLIER fails after the redeploys, in one form or
            % another. Required, so that its going away shows. Its problems
            % from then on leave SCENARIO; ASIDE says what went.
            [aside.verdict, ~, lines] = expectedCrash(label, ...
                [scenario.processProblems; scenario.differences], earlier, ...
                scenario.moves, scenario.firstCrash, scenario.ran, scenario.exits);
            aside.lines = strings(0, 1);
            if aside.verdict ~= "appeared"
                return
            end
            scenario.processProblems = scenario.processProblems( ...
                ~ismember(scenario.processProblems, lines));
            scenario.differences = scenario.differences(~ismember(scenario.differences, lines));
            aside.lines = label + ": " + earlier + " failed after the redeploys, as a " + ...
                "release before " + test.EnumsSavedBefore + " does (MV-24); its " + ...
                numel(lines) + " problems from then on are set aside.";
            test.log(matlab.unittest.Verbosity.Terse, aside.lines + newline + ...
                strjoin("    " + extractBefore(lines + " ", min(strlength(lines) + 1, 200)), newline));
        end

        function [result, crash] = untilNoKnownCrash(test, label, attempt)
            % Run ATTEMPT(k) until it doesn't crash with MCOS's
            % path-management assertion (MV-23), CrashAttempts times at
            % most. ATTEMPT returns [result, crash, problems found]. A
            % discarded attempt's problems are logged, so none is lost
            % unseen. The worker processes used carry over (Pids), so each
            % retry still has to start in a fresh one.
            attempts = test.CrashAttempts;
            for k = 1:attempts
                [result, crash, found] = attempt(k);
                if crash == ""
                    return
                end
                text = label + ", attempt " + k + " of " + attempts + ": the worker " + ...
                    "crashed in MCOS's path management (MV-23, " + crash + ").";
                if ~isempty(found)
                    text = text + " Its " + numel(found) + " problems, discarded:" + newline + ...
                        strjoin("    " + found, newline);
                end
                test.log(matlab.unittest.Verbosity.Terse, text);
            end
        end

        function scenario = runScenario(test, label, order, ref, between)
            % One shared-worker scenario: Rounds rounds, the archives' call
            % sets interleaved one call at a time, then a probe of each.
            % BETWEEN{r} (S4), if any, runs before round r + 1: it takes the
            % probes so far and returns [probes, problems, moved], MOVED
            % naming the archive it redeployed and the copy it replaced.
            if numel(between) > test.Rounds - 1
                error("xv:Scenario", "%s has %d moves, but only %d rounds to put them before.", ...
                    label, numel(between), test.Rounds);
            end
            moves = struct("archive", {}, "old", {}, "after", {}, "round", {});
            scenario.firstCrash = struct("archive", {}, "round", {});
            scenario.ran = struct("archive", {}, "round", {});
            scenario.processProblems = strings(0, 1);
            scenario.differences = strings(0, 1);
            scenario.evidence = strings(0, 1);
            scenario.classes = dictionary(order, {strings(1, 0), strings(1, 0)});
            probes = noProbes();
            mark = restartFresh(test, order);
            for round = 1:test.Rounds
                if round > 1 && numel(between) >= round - 1
                    [p, problems, moved] = between{round - 1}(probes);
                    probes = [probes, p]; %#ok<AGROW>
                    scenario.processProblems = [scenario.processProblems; label + ", " + problems];
                    moved.after = numel(probes);
                    moved.round = round;
                    moves(end + 1) = moved; %#ok<AGROW>
                end
                outcomes = interleave(test, order);
                for j = 1:2
                    where = problemWhere(label, round, order(j));
                    differences = checkOutcomes(where, ref{order(j)}, outcomes{j});
                    crashes = findCrashes(where, outcomes{j});
                    if ~isempty(crashes) && isempty(scenario.firstCrash)
                        scenario.firstCrash = struct("archive", order(j), "round", round);
                    end
                    if ~isempty(outcomes{j})
                        scenario.ran(end + 1) = struct("archive", order(j), "round", round);
                    end
                    scenario.differences = [scenario.differences; differences];
                    scenario.processProblems = [scenario.processProblems; crashes];
                    scenario.evidence = [scenario.evidence; differences; crashes];
                    [p, classes, ~, text] = probe(test, order(j));
                    probes(end + 1) = p; %#ok<AGROW>
                    if ~p.ok
                        % With its round, so a crash's consequences can be
                        % told from what came before it (expectedCrash).
                        scenario.processProblems(end + 1, 1) = label + " round " + round + ...
                            ", " + probeProblem(order(j), text);
                    end
                    scenario.classes(order(j)) = {union(scenario.classes{order(j)}, classes)};
                end
            end
            scenario.processProblems = [scenario.processProblems; ...
                checkProcesses(label, probes, test.Releases, test.Pids)];
            for m = moves
                % After a redeploy, the archive's copy is a new one. If no
                % probe of it succeeded, that shows as a probe problem.
                later = probes(m.after + 1:end);
                later = later([later.archive] == m.archive & [later.ok]);
                if ~isempty(later) && any([later.ctfroot] == m.old)
                    scenario.processProblems(end + 1, 1) = label + ", " + m.archive + ...
                        ": its copy from before the redeploy (" + m.old + ") still answered.";
                end
            end
            scenario.moves = moves;
            pids = [probes([probes.ok]).pid];
            [logProblems, scenario.crash, scenario.exits] = logSince(test, label, mark, pids);
            scenario.processProblems = [scenario.processProblems; logProblems];
            scenario.evidence = [scenario.evidence; ...
                logProblems(contains(logProblems, "class-system errors"))];
            test.Pids = [test.Pids, pids];
        end

        function outcomes = interleave(test, order)
            % One round: the two archives' call sets, one call at a time.
            % OUTCOMES{j} holds archive ORDER(j)'s, with fields step and
            % outcome.
            plans = {callSetPlan(test.Tools{order(1)}), callSetPlan(test.Tools{order(2)})};
            clients = {dictionary(string.empty, cell.empty), dictionary(string.empty, cell.empty)};
            outcomes = {struct("step", {}, "outcome", {}), struct("step", {}, "outcome", {})};
            for k = 1:max(numel(plans{1}), numel(plans{2}))
                for j = 1:2
                    if k <= numel(plans{j})
                        [o, clients{j}] = runCallStep(test.Server.Url, order(j), ...
                            plans{j}(k), clients{j}, test.DataFile);
                        outcomes{j}(end + 1) = struct("step", plans{j}(k).label, "outcome", o);
                    end
                end
            end
            for j = 1:2
                disconnectAll(clients{j});
            end
        end

        function [p, problems, moved] = hotRedeploy(test, name, probes)
            % S4: upload NAME again over itself, in the running worker, and
            % wait for its new copy (<archive>_<n>) to answer. For a few
            % seconds the old copy goes on answering; its probes count too.
            moved = struct("archive", name, "old", lastCopy(probes, name));
            test.Server.deploy(test.Ctfs(name));
            [p, problems] = waitForNewCopy(test, name, moved.old);
        end

        function [p, problems, moved] = undeployAndDeploy(test, name, probes)
            % S4: remove NAME, then deploy it again. It isn't probed here: a
            % probe would load framework classes outside the call set.
            moved = struct("archive", name, "old", lastCopy(probes, name));
            test.Server.undeploy(name);
            test.Server.deploy(test.Ctfs(name));
            p = noProbes();
            problems = strings(0, 1);
        end

        function [p, problems] = waitForNewCopy(test, name, old)
            % Probe NAME until a copy other than OLD answers. Only answers
            % count: while the copies change over, a probe can fail. But a
            % probe that crashed the worker is a problem: nothing else would
            % show the crash was the current build's (expectedCrash).
            p = noProbes();
            problems = strings(0, 1);
            wait = 120;
            started = tic;
            while toc(started) < wait
                [q, ~, ~, text] = probe(test, name);
                problems = [problems; findCrashes(name + ", waiting for its new copy", ...
                    struct("step", "a probe", "outcome", text))]; %#ok<AGROW>
                if q.ok
                    p(end + 1) = q; %#ok<AGROW>
                    if q.ctfroot ~= old
                        return
                    end
                end
                pause(2);
            end
            problems(end + 1, 1) = name + ": no new copy answered within " + wait + ...
                " seconds of its redeploy.";
        end

        function [result, crash, found] = removeFirstArchive(test, label, a, b, ref, attempt)
            % One attempt at S4c, in a fresh worker: A's call set, then B's,
            % then A removed, then B's twice more, then A deployed again and
            % its call set. REF maps each archive to its reference. RESULT
            % has PROBLEMS, which fail the test, and GAP, what went wrong in
            % B's first call set after the removal (MV-23). CRASH is
            % noteExits's answer; FOUND, every problem, for a discarded
            % attempt's log.
            if attempt > 1
                test.Server.deploy(test.Ctfs(a));   % the last attempt removed it
            end
            mark = restartFresh(test, [a, b]);
            url = test.Server.Url;
            runCallSet(url, a, test.Tools{a}, test.DataFile);  % the classes load from A's files
            [pa, ~, e1] = probe(test, a);
            before = runCallSet(url, b, test.Tools{b}, test.DataFile);
            [p1, ~, e2] = probe(test, b);
            logRemoved = strlength(test.Server.mainLog());
            test.Server.undeploy(a);
            after = runCallSet(url, b, test.Tools{b}, test.DataFile);
            [p2, ~, e3] = probe(test, b);
            logAgain = strlength(test.Server.mainLog());
            again = runCallSet(url, b, test.Tools{b}, test.DataFile);
            [p3, ~, e4] = probe(test, b);
            % A's new copy loads its definitions afresh (MV-23).
            test.Server.deploy(test.Ctfs(a));
            back = runCallSet(url, a, test.Tools{a}, test.DataFile);
            [p4, ~, e5] = probe(test, a);

            probes = [pa, p1, p2, p3, p4];
            if ~p2.ok
                probes(3) = [];   % the gap's, reported there
            end
            whereBefore = label + ", " + b + " before " + a + " was removed";
            whereAfter = label + ", " + b + " after " + a + " was removed";
            whereAgain = label + ", " + b + " once more";
            whereBack = label + ", " + a + " deployed again";
            % The probe is an MCP request too: one failing just after the
            % removal is part of the gap.
            problems = [label + ", " + [e1; e2; e4; e5]; ...
                checkOutcomes(whereBefore, ref{b}, before); findCrashes(whereBefore, before); ...
                findCrashes(whereAfter, after); ...
                checkOutcomes(whereAgain, ref{b}, again); findCrashes(whereAgain, again); ...
                checkOutcomes(whereBack, ref{a}, back); findCrashes(whereBack, back); ...
                checkProcesses(label, probes, test.Releases)];
            % The gap is only what the defect does: an error naming an
            % enumeration (the report's "Unable to create enumeration
            % instance", "'[]' is not a member of enumeration"), or a step
            % skipped after one. A wrong value, or any other error, counts.
            afterDifferences = checkOutcomes(whereAfter, ref{b}, after);
            isGapStep = (contains(afterDifferences, "got      ERROR") & ...
                contains(afterDifferences, "enumeration")) | ...
                contains(afterDifferences, "got      SKIPPED:");
            gap = afterDifferences(isGapStep);
            problems = [problems; afterDifferences(~isGapStep)];
            if contains(e3, "enumeration")
                gap = [gap; whereAfter + ", " + e3];
            else
                problems = [problems; whereAfter + ", " + e3];
            end
            % C4 for the whole attempt (logSince). C8 window by window:
            % class-system errors just after the removal are the gap, and
            % any before it, or after B's recovery, are problems.
            [logProblems, crash, ~, slice] = logSince(test, label, mark, [probes([probes.ok]).pid]);
            problems = [problems; logProblems(~contains(logProblems, "class-system errors"))];
            removal = "";
            if strlength(slice) > 0
                removed = logRemoved - mark.logStart;
                recovered = logAgain - mark.logStart;
                removal = extractAfter(extractBefore(slice, recovered + 1), removed);
                classErrors = @(where, text) only(checkMainLog(where, text), "class-system errors");
                problems = [problems; ...
                    classErrors(whereBefore, extractBefore(slice, removed + 1)); ...
                    classErrors(whereAgain + " and " + a + " deployed again", ...
                    extractAfter(slice, recovered))];
                gap = [gap; classErrors(whereAfter, removal)];
            end
            lines = splitlines(removal);
            unreadable = lines(contains(lines, "Failed to open file"));
            if ~isempty(unreadable)
                gap(end + 1, 1) = whereAfter + ": the worker couldn't read files of the " + ...
                    "removed copy:" + newline + strjoin("    " + unreadable, newline);
            end
            result = struct("problems", problems, "gap", gap);
            found = [problems; gap];
        end

        function mark = restartFresh(test, names)
            % A fresh worker, with the archives redeployed and discoverable.
            % MARK is where a scenario starts, for logSince: the time, and
            % main.log's length and first characters.
            mark.since = datetime("now") - seconds(5);
            test.Server.restart();
            test.Server.waitForArchives(names);
            log = test.Server.mainLog();
            mark.logStart = strlength(log);
            mark.logHead = extractBefore(log, min(strlength(log), 200) + 1);
        end

        function [problems, crash, exits, slice] = logSince(test, label, mark, pids)
            % C4 and C8 from main.log since MARK (restartFresh), and the
            % crash handling (noteExits) for the worker processes PIDS.
            % SLICE is the text checked. A log that was rotated or replaced
            % since MARK, which its first characters show, can't be checked;
            % nor can one that never shows a worker starting, since a change
            % in MPS's wording would hide every restart.
            crash = "";
            exits = 0;
            slice = "";
            log = test.Server.mainLog();
            if strlength(log) < mark.logStart || ~startsWith(log, mark.logHead)
                problems = label + ": main.log was rotated or replaced during the " + ...
                    "scenario, so C4 and C8 couldn't be checked.";
                return
            end
            problems = strings(0, 1);
            if ~contains(log, workerLinePattern("started"))
                problems(end + 1, 1) = label + ": main.log never shows a worker " + ...
                    "starting, so C4 can't see restarts: has MPS's wording changed " + ...
                    "(workerLinePattern)?";
            end
            slice = extractAfter(log, mark.logStart);
            problems = [problems; checkMainLog(label, slice)];
            [crash, exits] = noteExits(test, label, slice, mark.since, pids);
        end

        function [crash, exits] = noteExits(test, label, logText, since, pids)
            % If a worker exited in LOGTEXT (main.log since the scenario
            % began at SINCE), save the logs and any crash dumps
            % (saveEvidence), and say what the dumps show. EXITS counts the
            % exits. CRASH names the dumps that show MCOS's path-management
            % assertion (MV-23, knownCrash), and is "" unless they account
            % for every exit: one such dump of the processes PIDS per exit,
            % and no dump of those processes showing anything else.
            crash = "";
            exits = count(logText, workerLinePattern("exited"));
            if exits == 0
                return
            end
            dumps = test.Server.crashDumps(since);
            folder = test.Server.saveEvidence(label, dumps);
            [known, which, others] = knownCrash(dumps, pids);
            text = label + ": " + exits + " worker exit(s). Crash dumps since the scenario " + ...
                "began: " + numel(dumps) + ".";
            if known && isempty(others) && numel(which) >= exits
                crash = strjoin(which, ", ");
                text = text + " " + crash + " shows MCOS's path-management assertion (MV-23).";
            elseif known
                text = text + " " + strjoin(which, ", ") + " shows MCOS's path-management " + ...
                    "assertion, but they don't account for every exit (" + numel(which) + ...
                    " for " + exits + "; other dumps: " + strjoin([others; ""], " ") + ...
                    "), so the crash counts.";
            elseif ~isempty(dumps)
                text = text + " None shows MCOS's path-management assertion for the " + ...
                    "scenario's processes (" + strjoin(string(pids), ", ") + "): " + ...
                    strjoin(dumps, ", ");
            end
            if folder ~= ""
                text = text + " Logs and dumps saved to " + folder + ".";
            end
            test.log(matlab.unittest.Verbosity.Terse, text);
        end

        function build = pingBuild(test, name)
            % The framework identity an archive's ping answer names, or "".
            r = matlab.net.http.RequestMessage(matlab.net.http.RequestMethod.GET).send( ...
                matlab.net.URI(test.Server.Url + "/" + name + "/ping"));
            field = r.getFields(prodserver.mcp.internal.r1_7_1.internal.Constants.FrameworkIdentityHeader);
            build = "";
            if ~isempty(field)
                build = string(field(1).Value);
            end
        end

        function verifyRefused(test, e, name, label)
            % The probe error E, for archive NAME, is the worker guard's
            % refusal: a protocol error whose data.code is the published
            % code. The code is checked by asking NAME directly, since the
            % client's error carries only the message and -32603; the
            % guard's wording is tFrameworkGuard's to test.
            test.verifySubstring(e, "(code -32603)", label);
            test.verifyEqual(refusalCode(test, name), test.Conflict, label);
        end

        function code = refusalCode(test, name)
            % The error.data.code archive NAME answers an MCP request with,
            % or "" if its answer has none.
            body = struct("jsonrpc", "2.0", "id", 1, "method", "initialize", "params", ...
                struct("protocolVersion", "2025-06-18", "capabilities", struct(), ...
                "clientInfo", struct("name", "tCrossRelease", "version", "1")));
            request = matlab.net.http.RequestMessage(matlab.net.http.RequestMethod.POST, ...
                [matlab.net.http.field.ContentTypeField("application/json"), ...
                matlab.net.http.HeaderField("Accept", "application/json, text/event-stream")], ...
                matlab.net.http.MessageBody(body));
            code = "";
            try
                data = request.send(matlab.net.URI(test.Server.Url + "/" + name + "/mcp")).Body.Data;
                if ischar(data) || isstring(data)
                    data = jsondecode(char(data));
                end
                code = string(data.error.data.code);
            catch
            end
        end

        function assumePlainNamed(test)
            % S5 and S4b need two builds of different identity, which only
            % plain-named copies have.
            test.assumeEqual(test.Renamed, "", "In a renamed copy, builds " + ...
                "are their release, and two of one release can share a worker.");
        end

        function [p, classes, problems, text] = probe(test, name)
            % The archive's probe, as checkProcesses takes it, the classes it
            % listed, and a problem if it failed: without the probe, nothing
            % shows which worker answered. TEXT is the failure, as
            % outcomeText writes it, or "".
            p = noProbe(name);
            classes = strings(1, 0);
            problems = strings(0, 1);
            text = "";
            try
                r = probeArchive(test.Server.Url, name);
                p.ok = true;
                p.pid = r.pid;
                p.count = r.count;
                p.release = r.release;
                p.multimcos = r.multimcos;
                p.ctfroot = r.ctfroot;
                classes = r.classes;
            catch e
                text = outcomeText(e);
                problems(end + 1, 1) = probeProblem(name, text);
            end
        end
    end
end

function p = only(problems, kind)
% The PROBLEMS that contain KIND.
    p = problems(contains(problems, kind));
end

function p = noProbe(name)
% A probe of NAME that hasn't answered, with the fields checkProcesses takes.
    p = struct("archive", string(name), "ok", false, "pid", NaN, "count", NaN, ...
        "release", "", "multimcos", "", "ctfroot", "");
end

function p = noProbes()
% No probes, with the fields of noProbe, so probes concatenate.
    p = repmat(noProbe(""), 1, 0);
end

function copy = lastCopy(probes, name)
% The copy (ctfroot) of NAME that last answered a probe; "" if none did.
    mine = probes([probes.archive] == name & [probes.ok]);
    copy = "";
    if ~isempty(mine)
        copy = mine(end).ctfroot;
    end
end

function writeReport(a, b, report, dropped)
    file = string(getenv("MW_MCP_XV_REPORT"));
    if file == ""
        return
    end
    lines = ["## " + a + " with " + b; ""; ...
        "Problems: " + numel(report.problems); ""; ...
        "    " + report.problems(:); ""; ...
        "Scenarios set aside: " + numel(report.setAside); ""; ...
        "    " + report.setAside(:); ""; ...
        "Framework classes " + a + " loaded: " + numel(report.classes); ""; ...
        "    " + report.classes(:); ""; ...
        "Tools dropped from earlier releases: " + numel(dropped); ""; ...
        "    " + dropped(:); ""];
    writelines(lines, file, WriteMode="append");
end
