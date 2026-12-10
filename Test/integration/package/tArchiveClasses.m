classdef tArchiveClasses < matlab.unittest.TestCase
% The archives a renamed copy of the framework builds hold only that
% release's framework classes: no plain-named class of the manifest, and no
% other release's (checkArchive, scripts/package). Run in a copy
% renameClasses wrote; in a clone, where every class has its plain name,
% the tests are skipped. CI's "Renamed Copy Tests" job runs them. A
% hand-written wrapper (Earthquake's) checks build's rewrite of it.
% Implementation plan slice 4, the archive file check.

% Copyright 2026 The MathWorks, Inc.

    properties (Access = private)
        Root (1,1) string = ""
        Out (1,1) string = ""
        Release (1,1) string = ""
    end

    properties (TestParameter)
        Example = struct( ...
            "primeSequence", struct("folder", "Examples/Primes", "fcn", "primeSequence", "wrapper", ""), ...
            "cleanSignal", struct("folder", "Examples/Periodic Noise", "fcn", "cleanSignal", "wrapper", ""), ...
            "plotTrajectories", struct("folder", "Examples/Earthquake", "fcn", "plotTrajectories", ...
                "wrapper", "plotTrajectoriesMCP.m"))
    end

    methods (TestClassSetup)
        function needARenamedCopy(test)
            plain = "prodserver.mcp" + ".MCPConstants"; % renameClasses:ok
            why = "This copy of the framework has plain-named classes; " + ...
                "the check applies to a copy renameClasses wrote.";
            if getenv("MW_MCP_EXPECT_RENAMED") == "1"
                % CI's renamed-copy steps: there, a plain MCPConstants means
                % the renaming broke, and skipping would hide it.
                test.assertNotEqual(exist(plain, "class"), 8, ...
                    "MW_MCP_EXPECT_RENAMED is set, but " + why);
            else
                test.assumeNotEqual(exist(plain, "class"), 8, why);
            end
            test.Release = prodserver.mcp.internal.r1_7_1.MCPConstants.ServerVersion;
            test.Root = string(prodserver.mcp.internal.packageFolder());
            test.applyFixture(matlab.unittest.fixtures.PathFixture( ...
                fullfile(test.Root, "scripts", "package")));
            test.Out = string(test.applyFixture( ...
                matlab.unittest.fixtures.TemporaryFolderFixture).Folder);
        end
    end

    methods (Test)
        function anExamplesArchiveHoldsOnlyThisRelease(test, Example)
            test.applyFixture(matlab.unittest.fixtures.PathFixture( ...
                fullfile(test.Root, Example.folder)));
            % plotTrajectories has a hand-written wrapper, which names
            % framework classes by their plain names: build rewrites its
            % copy (slice 6), or the archive holds a plain name.
            args = {};
            if Example.wrapper ~= ""
                args = {"wrapper", fullfile(test.Root, Example.folder, Example.wrapper)};
            end
            % A framework name build couldn't rename is a warning; here it
            % fails the build.
            for id = ["prodserver:mcp:UnknownFrameworkName", "prodserver:mcp:FrameworkNameNotRewritten"]
                state = warning("error", id);
                test.addTeardown(@() warning(state));
            end
            ctf = prodserver.mcp.build(Example.fcn, args{:}, ...
                folder=fullfile(test.Out, Example.fcn));
            if Example.wrapper ~= ""
                % checkArchive goes by file names, and a copy that kept a
                % plain name adds no file, so check the copy itself
                % (release 1.7.1 review, V-3).
                copy = dir(fullfile(test.Out, Example.fcn, "**", Example.wrapper));
                test.assertNumElements(copy, 1, "build's copy of " + Example.wrapper);
                text = fileread(fullfile(copy.folder, copy.name));
                renaming = prodserver.mcp.internal.classRenaming();
                test.assertNotEmpty(renaming, "This renamed copy has no list of renamed classes.");
                plain = keys(renaming.Names);
                test.verifyEmpty(plain(arrayfun(@(p) contains(text, p), plain)), ...
                    "build's copy of " + Example.wrapper + " still names classes by their plain names.");
                test.verifyTrue(contains(text, renaming.Stem), ...
                    "build's copy of " + Example.wrapper + " names no class of this release.");
            end
            [problems, classes] = checkArchive(ctf, test.Release);
            test.verifyEmpty(problems, Example.fcn + "'s archive: " + ...
                strjoin(problems, "; "));
            test.log(matlab.unittest.Verbosity.Detailed, sprintf( ...
                "%s: %d framework files under release %s.", ...
                Example.fcn, numel(classes), test.Release));
        end
    end
end
