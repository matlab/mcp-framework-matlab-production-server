classdef tDeployGuard < MockCaller
% deploy's framework check, against a mock MATLAB Production Server
% (tDeployGuard.yaml): it warns about an archive whose framework classes may
% clash in a worker with another archive's, and deploys it anyway. It reads
% the other archives' builds from one discovery request, and pings none.
% Archives built with framework releases from 1.7.1 on, whose classes carry
% the release in their names, clash with nothing.
%
% The archives are fake: zip files holding only a definition file, which is
% where build records the framework identity (deployedFrameworkIdentity, archiveFrameworkIdentity).
% Verification is off, so the only requests are the check's and the upload.

% Copyright 2026 The MathWorks, Inc.

    properties (Constant)
        Config = "tDeployGuard.yaml"
        Conflict = "prodserver:mcp:FrameworkVersionConflict"
    end

    properties
        url
        folder
    end

    methods (TestMethodSetup)
        function start(test)
            endpoint = startMcpServer(test, test.Config);
            test.url = string(extractBefore(endpoint, "/mcp"));
            test.folder = string(test.applyFixture( ...
                matlab.unittest.fixtures.TemporaryFolderFixture).Folder);
        end
    end

    methods (Access = private)

        function ctf = archive(test, name, build)
        % A fake archive NAME.ctf whose definition file records BUILD, or no
        % build for missing, as an archive built before 1.7.1.
            root = fullfile(test.folder, name);
            where = fullfile(root, "fsroot", "work", name);
            mkdir(where);
            s = struct(prodserver.mcp.internal.r1_7_1.MCPConstants.DefinitionVariable, struct());
            if ~ismissing(build)
                [~, variable] = prodserver.mcp.internal.deployedFrameworkIdentity();
                s.(variable) = build;
            end
            save(fullfile(where, prodserver.mcp.internal.r1_7_1.MCPConstants.DefinitionFile), "-struct", "s");
            zip(fullfile(test.folder, name + ".zip"), "fsroot", root);
            ctf = fullfile(test.folder, name + ".ctf");
            movefile(fullfile(test.folder, name + ".zip"), ctf);
        end

        function deploy(test, ctf, varargin)
            prodserver.mcp.deploy(ctf, test.url, "retry", 1, "delay", 0.1, ...
                "timeout", 5, "verify", 0, varargin{:});
        end

        function text = warned(test, ctf, id)
        % Deploy CTF, verifying the last warning it gave is ID; the
        % warning's text.
            lastwarn("", "");
            test.deploy(ctf);   % the warning shows in the test's output
            [text, got] = lastwarn();
            text = string(text);
            test.verifyEqual(string(got), id, text);
        end

        function n = uploads(test)
            n = test.requestCount("POST", "/api/archives") + ...
                test.requestCount("PUT", "/api/archives");
        end
    end

    methods (Test)

        function theArchiveRecordsItsBuild(test)
            test.verifyEqual(prodserver.mcp.internal.archiveFrameworkIdentity( ...
                test.archive("mine", "dev-bbb")), "dev-bbb");
            test.verifyTrue(ismissing(prodserver.mcp.internal.archiveFrameworkIdentity( ...
                test.archive("old", missing))));
            fake = fullfile(test.folder, "notazip.ctf");
            writelines("not a zip file", fake);
            test.verifyTrue(ismissing(prodserver.mcp.internal.archiveFrameworkIdentity(fake)));
        end

        function theSameBuildIsDeployedQuietly(test)
            ctf = test.archive("mine", "dev-aaa");
            test.verifyWarningFree(@() test.deploy(ctf));
            test.verifyEqual(test.uploads(), 1);
            test.verifyEqual(test.requestCount("GET", "/api/discovery"), 1);
        end

        function anotherDevelopmentBuildIsWarnedAboutAndDeployed(test)
            text = test.warned(test.archive("mine", "dev-bbb"), test.Conflict);
            test.verifyEqual(test.uploads(), 1, "A warning, not a refusal");
            test.verifySubstring(text, "devA (a development build of the framework (dev-aaa))");
            test.verifySubstring(text, "built with a development build of the framework (dev-bbb)");
            test.verifySubstring(text, "multi-MCOS mode");
            test.verifyFalse(contains(text, "force"), "There's no option to name");
            test.verifyFalse(contains(text, "rel ("), "rel's classes carry the release");
            test.verifyFalse(contains(text, "web ("), "web isn't an MCP archive");
        end

        function noArchiveIsPinged(test)
            % One discovery request, however many archives: a ping would load
            % each archive into a worker, and none answers on a cold server.
            test.warned(test.archive("mine", "dev-bbb"), test.Conflict);
            test.verifyEqual(test.requestCount("GET", "/api/discovery"), 1);
            for name = ["devA", "rel", "web"]
                test.verifyEqual(test.requestCount("GET", "/" + name + "/ping"), 0, name);
            end
        end

        function anArchiveBuiltBeforeTheGuardIsWarnedAbout(test)
            text = test.warned(test.archive("mine", missing), test.Conflict);
            test.verifySubstring(text, "built with a framework with no recorded identity (a release before 1.7.1");
            test.verifySubstring(text, "either may fail or return wrong results");
        end

        function theWarningCanBeAnError(test)
            % For a caller who wants deploy to refuse.
            was = warning("error", test.Conflict); %#ok<WNTAG>
            restore = onCleanup(@() warning(was));
            test.verifyError(@() test.deploy(test.archive("mine", "dev-bbb")), test.Conflict);
            test.verifyEqual(test.uploads(), 0, "Refused before the upload");
        end

        function aRenamedReleaseIsNotChecked(test)
            test.verifyWarningFree(@() test.deploy(test.archive("mine", "1.7.1")));
            test.verifyEqual(test.uploads(), 1);
            test.verifyEqual(test.requestCount("GET", "/api/discovery"), 0, ...
                "Its classes clash with nothing");
        end

        function anArchiveThatIsntMCPIsNotChecked(test)
            % No definition file: no framework classes to clash.
            root = fullfile(test.folder, "plain");
            mkdir(fullfile(root, "fsroot", "work"));
            writelines("x", fullfile(root, "fsroot", "work", "f.m"));
            zip(fullfile(test.folder, "plain.zip"), "fsroot", root);
            ctf = fullfile(test.folder, "plain.ctf");
            movefile(fullfile(test.folder, "plain.zip"), ctf);
            [build, isMCP] = prodserver.mcp.internal.archiveFrameworkIdentity(ctf);
            test.verifyFalse(isMCP);
            test.verifyTrue(ismissing(build));
            test.verifyWarningFree(@() test.deploy(ctf));
            test.verifyEqual(test.uploads(), 1);
            test.verifyEqual(test.requestCount("GET", "/api/discovery"), 0);
        end

        function theArchiveReplacedDoesNotCount(test)
            % devA itself, rebuilt from other source: it replaces the archive
            % that would clash with it.
            test.verifyWarningFree(@() test.deploy(test.archive("devA", "dev-bbb")));
            test.verifyEqual(test.uploads(), 1);
        end

        function withoutDiscoveryTheCheckIsSkipped(test)
            endpoint = startMcpServer(test, "tDeployGuardNoDiscovery.yaml");
            test.url = string(extractBefore(endpoint, "/mcp"));
            text = test.warned(test.archive("mine", "dev-bbb"), ...
                "prodserver:mcp:FrameworkCheckSkipped");
            test.verifySubstring(text, "--enable-discovery");
            test.verifyEqual(test.uploads(), 1, "Deployed anyway");
        end
    end
end
