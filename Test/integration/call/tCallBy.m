classdef tCallBy < prodserver.mcp.test.base.MCPCaller & ...
        prodserver.mcp.test.mixin.ExternalData
% Test explicit call-by-reference and call-by-value schema flags.

% Copyright 2025-2026 The MathWorks, Inc.

    methods (TestMethodSetup)
        function scratchSpace(test)
            import matlab.unittest.fixtures.TemporaryFolderFixture

            % Temporary folder for intermediate / generated artifacts
            tfolder = TemporaryFolderFixture;
            applyFixture(test,tfolder);
            test.tempFolder = tfolder.Folder;
        end
    end

    methods(Test)

        function byValue(test)
        % Test x-call-by: value
            import prodserver.mcp.internal.r1_7_1.MCPConstants
            import prodserver.mcp.internal.hasField

            % Requires parameter-focused test tools
            rtt = test.applyFixture(prodserver.mcp.test.mixin.RequireParamTools());
            test.toolFolder = rtt.toolFolder;

            % Uses x-call-by: value in schema for the return value, which
            % otherwise would be externalized, as it contains 289 elements,
            % which is over the limit of MCPConstants.MaxLiteralSize.
            fcn = "callByValue";
            test.applyFixture(prodserver.mcp.test.mixin.RemoveArchive(...
                test.server,fcn));

            % Expected result
            data = load(fullfile(rtt.toolFolder,"circles.mat"));
            expected = feval(fcn,data.circlesA,data.circlesB);

            % Build and deploy the MCP tool.
            ctf = prodserver.mcp.build(fcn,folder=test.tempFolder);
            endpoint = prodserver.mcp.deploy(ctf,test.host,test.port);

            for p = test.Protocols
                prodserver.mcp.internal.r1_7_1.client.Adapter.create(endpoint, action="clear");
                prodserver.mcp.internal.r1_7_1.client.Adapter.create(endpoint, protocol=p);

                % Call it.
                actual = prodserver.mcp.call(endpoint,fcn,data.circlesA,...
                    data.circlesB);
                test.verifyEqual(actual,expected, ...
                    "Circle intersections [" + p + "]");
            end
        end

        function byReference(test)
            % Test x-call-by: value
            import prodserver.mcp.internal.r1_7_1.MCPConstants
            import prodserver.mcp.internal.hasField

            % Requires parameter-focused test tools
            rtt = test.applyFixture(prodserver.mcp.test.mixin.RequireParamTools());
            test.toolFolder = rtt.toolFolder;

            % Uses x-call-by: value in schema for the return value, which
            % otherwise would be externalized, as it contains 289 elements,
            % which is over the limit of MCPConstants.MaxLiteralSize.
            fcn = "callByReference";
            test.applyFixture(prodserver.mcp.test.mixin.RemoveArchive(...
                test.server,fcn));

            % Expected result
            data = load(fullfile(rtt.toolFolder,"circles.mat"));
            expected = feval(fcn,data.circlesA,data.circlesB);

            % Build and deploy the MCP tool.
            ctf = prodserver.mcp.build(fcn,folder=test.tempFolder);
            endpoint = prodserver.mcp.deploy(ctf,test.host,test.port);

            for p = test.Protocols
                prodserver.mcp.internal.r1_7_1.client.Adapter.create(endpoint, action="clear");
                prodserver.mcp.internal.r1_7_1.client.Adapter.create(endpoint, protocol=p);

                % Externalized data for the first argument.
                urlFolder = string(test.tempFolder);
                caURL = stow(test,urlFolder,"circlesA",data.circlesA);

                % Externalized data for the output
                tfURL = sink(test,"intersect",test.tempFolder);

                % Call it.
                prodserver.mcp.call(endpoint,fcn,caURL,...
                    data.circlesB,tfURL=tfURL);

                actual = fetch(test, tfURL);

                test.verifyEqual(actual,expected, ...
                    "Circle intersections [" + p + "]");
            end
        end
    end
end
