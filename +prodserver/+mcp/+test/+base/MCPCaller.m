classdef MCPCaller < matlab.unittest.TestCase
% Base class for tests that invoke deployed MCP tools

% Copyright 2025-2026 The MathWorks, Inc.
    properties (Constant)
        % Every registered revision, from the registry rather than a literal,
        % so an added adapter is exercised by the integration suites without
        % a test edit. See MCPHandlerBase.protocolParam, which does the same
        % for the unit suites and explains why it matters.
        Protocols = prodserver.mcp.internal.r1_7_1.protocol.ProtocolRegistry.instance( ...
            ).supportedVersions()
    end

    properties
        server       % Full address of the server
        host         % Host name extracted from server
        port         % Port number of server, may be empty
        toolFolder   % Where to find the tools
        tempFolder   % Where to put generated artifacts and other junk
        dataFolder   % A folder accessible to the server
    end

    methods
        function setFolders(test,opt)
            arguments
                test matlab.unittest.TestCase
                opt.temp string = string.empty
                opt.data string = string.empty
            end

            % Only set the temp folder if it was provided as input
            if ~isempty(opt.temp)
                test.tempFolder = opt.temp;
            end

            % The data folder may be set by an environment variable.
            if isempty(opt.data)
                dataF = getenv(prodserver.mcp.internal.r1_7_1.MCPConstants.TestDataFolderEnvVar);
                if isempty(dataF)
                    if ~isempty(opt.temp)
                        test.dataFolder = opt.temp;
                    end
                else
                    test.dataFolder = dataF;
                end
            else
                test.dataFolder = opt.data;
            end
        end
    end


    methods(TestClassSetup)

        function requireActiveServer(test)
            % The environment variable MW_MCP_MPS_TEST_SERVER must be set
            % to a valid, active MPS server instance endpoint.

            test.server = getenv(prodserver.mcp.internal.r1_7_1.MCPConstants.TestServerEnvVar);

            test.assertTrue(~isempty(test.server), ...
  "Set environment variable " + prodserver.mcp.internal.r1_7_1.MCPConstants.TestServerEnvVar + ...
  " to network address of MPS instance to be used for testing.");

            % Setting the MW_MULTIMCOS_MODE environment variable to true
            % makes it much more likely that all these test will pass.

            % No way to make this check yet -- should be able to ask MPS
            % what mode the workers are running in.

            % mode = getenv(prodserver.mcp.internal.r1_7_1.internal.Constants.MultiMCOSEnvVar);
            % if isempty(mode) || strlength(mode) == 0 || (mode ~= "1" && mode ~= "true")
            %     warning("Set " + prodserver.mcp.internal.r1_7_1.internal.Constants.MultiMCOSEnvVar + ...
            %         " to ""true"" for more reliable testing. Tests may " +...
            %         " spuriously fail otherwise. After setting the " + ...
            %         "variable restart MATLB Production Server for the " + ...
            %         "changes to take effect.");
            % end

            healthQuery = test.server + "/api/health";
            response = webread(healthQuery);
            test.assertTrue(strcmp(response.status,"ok"), ...
                "Invalid response to health query " + healthQuery + ": " + ...
                response.status);

            % Extract host and port from the server address
            hostPattern = lookBehindBoundary(textBoundary("start") + wildcardPattern("Except",":") + ...
                "://") + wildcardPattern("Except",":") + ...
                lookAheadBoundary(characterListPattern(":/") | ...
                    textBoundary("end"));
            test.host = string(extract(test.server,hostPattern));
            portPattern = lookBehindBoundary(wildcardPattern + test.host + ":") + ...
                wildcardPattern + textBoundary("end");
            test.port = string(extract(test.server,portPattern));
        end

        function managePath(test)
            import matlab.unittest.fixtures.PathFixture

            projectRoot = prodserver.mcp.internal.packageFolder();
            test.toolFolder = fullfile(projectRoot, "Test", "tools", ...
                "toyTools");

            % Test tools folder onto the path
            test.applyFixture(PathFixture(test.toolFolder));
        end

    end
end
