classdef tMetrics < prodserver.mcp.test.base.MCPCaller
% Integration test for prodserver.mcp.metrics against a live MPS instance.
% Requires MW_MCP_MPS_TEST_SERVER to point to a running server.

% Copyright 2026 The MathWorks, Inc.

    properties
        endpoint
        archive
        toolName
    end

    methods (TestMethodSetup)
        function scratchSpace(test)
            import matlab.unittest.fixtures.TemporaryFolderFixture

            tfolder = TemporaryFolderFixture;
            applyFixture(test, tfolder);
            setFolders(test, temp=tfolder.Folder);
        end
    end

    methods (TestClassSetup)

        function buildAndDeploy(test)
            import matlab.unittest.fixtures.TemporaryFolderFixture

            test.archive = "MetricsIntTest";
            test.toolName = "toyScalarOne";

            test.applyFixture(prodserver.mcp.test.mixin.RemoveArchive( ...
                test.server, test.archive));

            tfolder = TemporaryFolderFixture;
            applyFixture(test, tfolder);

            ctf = prodserver.mcp.build(test.toolName, ...
                folder=tfolder.Folder, ...
                archive=test.archive);
            test.assertNotEmpty(ctf);

            test.endpoint = prodserver.mcp.deploy( ...
                ctf, test.host, test.port);

            % Make one call so that server and tool metrics are populated.
            prodserver.mcp.call(test.endpoint, test.toolName, 42);
        end

    end

    methods (Test)

        function mcpScopeReturnsFrameworkMetric(test)
        % MCP scope should include the framework request counter.
            import prodserver.mcp.internal.r1_7_1.MCPConstants

            catalog = prodserver.mcp.metrics(test.endpoint);
            m = catalog.scope(prodserver.mcp.metrics.Scope.MCP);

            names = [m.name];
            test.verifyTrue( ...
                any(names == MCPConstants.MCPRequestMetric), ...
                "MCP scope missing framework request metric");

            entry = catalog.name(MCPConstants.MCPRequestMetric);
            test.verifyGreaterThan( ...
                entry(1).value, 0, ...
                "Framework request count should be positive");
        end

        function serverScopeFiltersToArchive(test)
        % Server scope should return only metrics matching the archive.
            catalog = prodserver.mcp.metrics(test.endpoint);
            m = catalog.archive(test.archive);

            test.verifyNotEmpty(m, ...
                "Archive filter returned no metrics");

            for k = 1:numel(m)
                test.verifyEqual(m(k).archive, test.archive, ...
                    "Metric archive should match " + test.archive);
            end
        end

        function allScopeIncludesInstanceMetrics(test)
        % All scope should include MPS instance-level metrics.
            catalog = prodserver.mcp.metrics(test.endpoint);
            m = catalog.scope(prodserver.mcp.metrics.Scope.All);

            names = [m.name];
            hasInstance = any(startsWith(names, "matlabprodserver_"));
            test.verifyTrue(hasInstance, ...
                "All scope should include matlabprodserver_ metrics");
        end

        function toolCallMetricIncrements(test)
        % Calling a tool should increment its call counter by exactly 1.
            import prodserver.mcp.internal.r1_7_1.MCPConstants

            toolMetric = MCPConstants.MCPMetricPrefix + ...
                test.toolName + MCPConstants.MCPToolCallSuffix;

            for p = test.Protocols
                prodserver.mcp.internal.r1_7_1.client.Adapter.create(test.endpoint, ...
                    action="clear");
                prodserver.mcp.internal.r1_7_1.client.Adapter.create(test.endpoint, ...
                    protocol=p);
                    
                % Baseline -- must test against the most recent archive. Use archive
                % suffix to determine which was deployed most recently --
                % highest number is most recent. If no suffix, there was
                % only one ever deployed.
                catalog = prodserver.mcp.metrics(test.endpoint);
                entry = catalog.filter(name=toolMetric,archive=test.archive);
                latest = [];
                if isempty(entry)
                    before = 0;
                else
                    sfx = arrayfun(@(e)str2double(e.suffix),entry);
                    if any(~isnan(sfx))
                        latest = max(sfx);
                        entry = entry(sfx == latest);
                    end
                    before = entry.value;
                end

                % Make one tool call
                prodserver.mcp.call(test.endpoint, test.toolName, 7);

                % After — poll until the metric increments (CI can be slow)
                after = before;
                for attempt = 1:10
                    catalog = prodserver.mcp.metrics(test.endpoint);
                    entry = catalog.filter(name=toolMetric, ...
                        archive=test.archive,suffix=latest);
                    test.assertNotEmpty(entry, ...
                        "Tool call metric should exist after call [" + p + "]");
                    after = entry(1).value;
                    if after > before
                        break
                    end
                    pause(0.5);
                end

                test.verifyEqual(after, before + 1, ...
                    "Tool call metric should increment by 1 [" + p + "]");
            end
        end

        function duplicateToolNameAcrossArchivesRetainsCorrectValue(test)
        % Two archives with the same tool should not collide in
        % the parsed metrics.
            import prodserver.mcp.internal.r1_7_1.MCPConstants
            import matlab.unittest.fixtures.TemporaryFolderFixture

            archiveA = "MetricsDupA";
            archiveZ = "MetricsDupZ";

            test.applyFixture(prodserver.mcp.test.mixin.RemoveArchive( ...
                test.server, archiveA));
            test.applyFixture(prodserver.mcp.test.mixin.RemoveArchive( ...
                test.server, archiveZ));

            tfolderA = TemporaryFolderFixture;
            applyFixture(test, tfolderA);
            ctfA = prodserver.mcp.build(test.toolName, ...
                folder=tfolderA.Folder, archive=archiveA);
            endpointA = prodserver.mcp.deploy(ctfA, test.host, test.port);

            tfolderZ = TemporaryFolderFixture;
            applyFixture(test, tfolderZ);
            ctfZ = prodserver.mcp.build(test.toolName, ...
                folder=tfolderZ.Folder, archive=archiveZ);
            endpointZ = prodserver.mcp.deploy(ctfZ, test.host, test.port);

            % Call tool on archive A three times, archive Z once, for each
            % protocol.
            for p = test.Protocols
                prodserver.mcp.internal.r1_7_1.client.Adapter.create(endpointA, ...
                    action="clear");
                prodserver.mcp.internal.r1_7_1.client.Adapter.create(endpointA, ...
                    protocol=p);
                prodserver.mcp.internal.r1_7_1.client.Adapter.create(endpointZ, ...
                    action="clear");
                prodserver.mcp.internal.r1_7_1.client.Adapter.create(endpointZ, ...
                    protocol=p);

                prodserver.mcp.call(endpointA, test.toolName, 1);
                prodserver.mcp.call(endpointA, test.toolName, 2);
                prodserver.mcp.call(endpointA, test.toolName, 3);
                prodserver.mcp.call(endpointZ, test.toolName, 4);
            end

            nProtocols = numel(test.Protocols);
            toolMetric = MCPConstants.MCPMetricPrefix + ...
                test.toolName + MCPConstants.MCPToolCallSuffix;

            catalog = prodserver.mcp.metrics(endpointA);
            entry = catalog.name(toolMetric);
            entry = entry([entry.archive] == archiveA);
            test.verifyNotEmpty(entry, ...
                "Tool call metric should exist for archive A");
            test.verifyEqual(entry(1).value, 3 * nProtocols, ...
                "Tool call metric should reflect calls to archive A (" + ...
                string(3 * nProtocols) + "), not be overwritten by " + ...
                "archive Z (" + string(1 * nProtocols) + ")");
        end

        function unknownArchiveThrowsError(test)
        % The catalog holds every metric on the instance, so an endpoint
        % naming an archive the server doesn't have must be an error, not
        % an answer.
            missing = test.archive + "NoSuchArchive";
            test.verifyError( ...
                @() prodserver.mcp.metrics(test.server + "/" + missing + "/mcp"), ...
                "prodserver:mcp:UnknownArchive");
        end

        function bareServerAddress(test)
        % A server address names no archive: no check, the whole catalog.
        % With or without a trailing slash.
            for s = [strip(test.server, "right", "/"), ...
                    strip(test.server, "right", "/") + "/"]
                catalog = prodserver.mcp.metrics(s);
                test.verifyClass(catalog, "prodserver.mcp.metrics.Catalog", s);
                test.verifyNotEmpty(catalog.scope("All"), s);
            end
        end

        function unreachableServerThrowsError(test)
        % Querying metrics from a server that refuses connections should
        % exhaust retries and throw ServerUnresponsive.
            test.verifyError( ...
                @() prodserver.mcp.metrics( ...
                    "http://localhost:1/fake/mcp", ...
                    retry=2, timeout=5, delay=0.1), ...
                "prodserver:mcp:ServerUnresponsive");
        end

    end
end
