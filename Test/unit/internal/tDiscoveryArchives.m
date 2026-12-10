classdef tDiscoveryArchives < matlab.unittest.TestCase
%tDiscoveryArchives Reading archives and their framework identities from a
%discovery answer: prodserver.mcp.internal.discoveryArchives and
%frameworkIdentityHelp, which deploy's check uses.

% Copyright 2026 The MathWorks, Inc.

    methods (Test)

        function theBuildRoundTrips(test)
            for build = ["dev-877b7e0957d18fc2", "1.7.1"]
                text = "Model Context Protocol entry point. " + ...
                    prodserver.mcp.internal.frameworkIdentityHelp(build) + ...
                    " MCP-Versions: 2025-06-18, 2026-07-28";
                test.verifyEqual(prodserver.mcp.internal.frameworkIdentityHelp(Help=text), ...
                    build, text);
            end
        end

        function helpWithoutABuildNamesNone(test)
            % A release before 1.7.1, and an archive built with
            % discovery=false (empty help).
            for help = {"Model Context Protocol entry point. MCP-Versions: 2025-06-18", ...
                    "", strings(1, 0)}
                test.verifyTrue(ismissing(prodserver.mcp.internal.frameworkIdentityHelp( ...
                    Help=help{1})));
            end
        end

        function theBuildIsFoundInAnyOfSeveralHelps(test)
            help = ["no build here", prodserver.mcp.internal.frameworkIdentityHelp("dev-aaa")];
            test.verifyEqual(prodserver.mcp.internal.frameworkIdentityHelp(Help=help), "dev-aaa");
        end

        function archivesAreReadFromTheListing(test)
            listed = jsondecode(discoveryJson());
            a = prodserver.mcp.internal.discoveryArchives(listed.archives);
            test.verifyEqual([a.name], ["devA", "old", "web", "1st"]);
            test.verifyEqual([a.isMCP], [true, true, false, true]);
            test.verifyEqual(prodserver.mcp.internal.frameworkIdentityHelp(Help=a(1).help), ...
                "dev-aaa");
            test.verifyTrue(ismissing(prodserver.mcp.internal.frameworkIdentityHelp(Help=a(2).help)));
            test.verifyEmpty(a(3).help);
        end

        function aListingThatIsntOneGivesNoArchives(test)
            test.verifyEmpty(prodserver.mcp.internal.discoveryArchives([]));
            test.verifyEmpty(prodserver.mcp.internal.discoveryArchives(struct()));
        end
    end
end

function json = discoveryJson()
% A discovery answer: an MCP archive naming its build, one built before
% 1.7.1 (no build), one that isn't MCP, and one whose name jsondecode
% renames (it starts with a digit), restored from its UUID.
    uuid = "_5338a235-078d-4d43-9b66-b27ee2feeb64";
    handler = @(help) """prodserver.mcp.internal.mcpHandler"": {""signatures"": " + ...
        "[{""help"": """ + help + """, ""inputs"": [], ""outputs"": []}]}";
    json = "{""discoverySchemaVersion"": ""1.0.0"", ""archives"": {" + ...
        """devA"": {""archiveUuid"": ""devA" + uuid + """, ""functions"": {" + ...
        handler("Model Context Protocol entry point. MCP-Framework-Identity: dev-aaa. " + ...
        "MCP-Versions: 2025-06-18") + "}}, " + ...
        """old"": {""archiveUuid"": ""old" + uuid + """, ""functions"": {" + ...
        handler("Model Context Protocol entry point. MCP-Versions: 2025-06-18") + "}}, " + ...
        """web"": {""archiveUuid"": ""web" + uuid + """, ""functions"": {" + ...
        """compute"": {""signatures"": [{""help"": ""Adds"", ""inputs"": [], ""outputs"": []}]}}}, " + ...
        """1st"": {""archiveUuid"": ""1st" + uuid + """, ""functions"": {" + ...
        handler("") + "}}}}";
end
