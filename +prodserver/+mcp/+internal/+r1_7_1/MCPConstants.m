classdef MCPConstants
%MCPConstants Constant values (DRY) related to the MCP protocol.
%Non-internal constants. Boundary between this enumeration and
%internal.Constants is a bit fuzzy, but generally internal.Constants is for
%values that the user never sees.

% Copyright 2025-2026 The MathWorks, Inc.

    properties (Constant)

        ProtocolVersion = 'MCP-Protocol-Version';
        ServiceVariable = "McpServices";
        DefinitionFile = prodserver.mcp.internal.r1_7_1.MCPConstants.ServiceVariable+".mat";
        DefinitionVariable = "mcpToolDefinition";
        ResourceVariable = "mcpServerResource";
        SignatureVariable = "signatures";
        ImporterVariable = "urlImport";
        NoWrapper = "None";
        AutoWrapper = "Auto";
        ContentType = 'Content-Type';
        ContentLength = 'Content-Length';
        Accept = 'Accept';
        % The Accept value every MCP POST must carry, in both revisions (G15).
        AcceptMCP = 'application/json, text/event-stream';
        Host = 'Host';
        MCP = "/mcp";
        Signature = "/signature";
        GroupName = "GroupName";
        WrapperFileSuffix = "MCP";
        ExternalParamSuffix = "URL";
        ExternOutGroup = "out";
        jrpcVersion = "2.0"

        Array = "array";   % JSONRPC array type
        DefaultArgType = "double";  

        DefsField = "dollarDefs"; % Can't use $defs, so...
        DefsJSON = "$defs";

        % MCP Apps: the app resource's MIME type, the definition-file flag
        % that says an archive has one, and the tool an app reads URIs with.
        AppResourceMimeType = "text/html;profile=mcp-app";
        AppResourceVariable = "mcpAppResource";
        Uri2JsonTool = "uri2json";

        % Schema keyword naming the MATLAB class of a JSON value that plain
        % JSON can't type on its own: "duration" for a number of seconds.
        MatlabClass_Field = "x_matlab_class";
        MatlabClass_JSON = "x-matlab-class";
        UIExtension_Field = "io_mcp_ui_extension";
        UIExtension_JSON = "io.modelcontextprotocol/ui";

        MetaField = "x_meta";
        MetaJSON = "_meta";

        ServerName = "MATLAB Production Server"
        % serverInfo.version. Tracks the framework release; update it
        % with every release. tServerVersion fails if it doesn't match
        % the newest release in ReleaseNotes.md.
        ServerVersion = "1.7.1"

        % The framework identity of the first archive to load this class in a
        % worker: a class's Constant values come from that archive, so
        % this calls its deployedFrameworkIdentity, not a later archive's. A later
        % archive's guard compares it with its own (frameworkGuard). Keep
        % it in every later release: an MCPConstants without it means a
        % release before 1.7.1 loaded first. Empty outside a deployed
        % archive.
        FrameworkIdentity = prodserver.mcp.internal.deployedFrameworkIdentity()

        % The Server header on every response the framework's handlers send
        % (XD19). char, as Production Server requires of header values.
        ServerHeader = 'MATLAB Production Server/Model Context Protocol'

        % Methods the MCP endpoint accepts: the Allow header of a 405 (G11).
        AllowedMethods = 'POST, DELETE'

        % Caching hints (2026-07-28 CacheableResult: ttlMs and cacheScope, G2).
        % Discovery and the lists come from the archive's immutable
        % definition and hold nothing caller-specific; redeployment is what
        % invalidates them. A resource body may depend on who asked, and a
        % wrongly public one could be served across authorization contexts,
        % so it is private. All four values are the spec's own examples.
        DefinitionCacheTtlMs = 300000
        DefinitionCacheScope = "public"
        ResourceCacheTtlMs = 60000
        ResourceCacheScope = "private"
        % Except: an app server's tools/list depends on the client, since
        % uri2json is listed only to clients that declared MCP Apps support.
        % The spec doesn't make capabilities part of a cache key, so a cached
        % list could reach a client it wasn't meant for: a public one through
        % a shared gateway, a private one within the same authorization
        % context. Not cached at all.
        ClientDependentCacheTtlMs = 0
        ClientDependentCacheScope = "private"

        % Standard JSON-RPC 2.0 error codes (shared across all protocols)
        ErrorParseError = -32700
        ErrorInvalidRequest = -32600
        ErrorMethodNotFound = -32601
        ErrorInvalidParams = -32602
        ErrorInternalError = -32603

        %
        % Claude Code and the Claude desktop can't read resources as first
        % class objects (kind of ironic, considering Anthropic invented
        % MCP). So, provide a resource-reading tool -- and build it into
        % every server. Claude itself suggested both this workaround and
        % this tool name.
        %

        ReadResourceTool = "read_mcp_resource";

        % 
        % Details of the wire-encoding as an LLM-friendly resource. Claude
        % itself suggested the format. It better not have been
        % hallucinating.
        % 

        WireEncodingResourceURI = ...
            "mcp://protocol/tools/wire-format/parameters/encoding_rules";

        WireEncodingResource = struct( ...
            "uri", prodserver.mcp.internal.r1_7_1.MCPConstants.WireEncodingResourceURI, ...
            "contents", fullfile(prodserver.mcp.internal.packageFolder(), ...
                "+prodserver", "+mcp", "+jsonrpc", "wire_encoding_rules.txt"), ...
            "name", "tool-parameter-encoding-rules", ...
            "description", "A concise description of the rules used to " + ...
                "JSON encode and decode data passed as parameters to any " + ...
                "tool hosted by this server.", ...
            "title", "Tool parameter encoding and decoding rules", ...
            "mimeType", prodserver.mcp.internal.r1_7_1.internal.Constants.MIMETypePlainText);

        WireEncodingInputMsg = "You must encode data as described by this MCP resource: " + ...
            prodserver.mcp.internal.r1_7_1.MCPConstants.WireEncodingResourceURI;

        WireEncodingOutputMsg = "You must decode data as described by this MCP resource: " + ...
            prodserver.mcp.internal.r1_7_1.MCPConstants.WireEncodingResourceURI;

        WireEncodingRequiredMsg = "You must read the MCP resource " + ...
            prodserver.mcp.internal.r1_7_1.MCPConstants.WireEncodingResourceURI + ...
            " in full and completely understand it before making any " + ...
            "call to this tool.";

        % The invertible encoding's text for the values JSON has no
        % literal for.
        NaNText = "NaN";
        InfText = "Inf";
        NegInfText = "-Inf";
        SpecialFloatText = [prodserver.mcp.internal.r1_7_1.MCPConstants.NaNText, ...
            prodserver.mcp.internal.r1_7_1.MCPConstants.InfText, ...
            prodserver.mcp.internal.r1_7_1.MCPConstants.NegInfText];
        NaTText = "NaT";
        % Under plain JSON, an output's Inf or -Inf is InfText or
        % NegInfText, which a number's schema allows as a string matching
        % this pattern (see allowNonFiniteNumbers).
        InfTextPattern = "^-?Inf$";

        % The JSON Schema format of ISO 8601 date-time text, and what a
        % message says when text isn't one.
        DateTimeFormat = "date-time";
        DateTimeExpected = "expected an ISO 8601 date-time, such as " + ...
            "2026-01-02T03:04:05Z";

        % The annotation of every schema of an invertibly encoded value.
        % wireEncodingArgTemplate.json carries the same text.
        InvertibleAnnotation = "Invertible wire encoding wrapper for " + ...
            "MCP Framework for MATLAB Production Server";

        %
        % Metrics
        %

        MCPMetricPrefix = "MCP_";
        MCPMetricSuffix = "_Request";
        % Total seconds an archive's requests took: MCP_<archive>_ElapsedTime.
        MCPElapsedTimeSuffix = "_ElapsedTime";
        % The framework's own request counter is named as if for an archive
        % of this name, which is why no archive may have it
        % (mustBeArchiveName): the two counters would be one.
        MCPFrameworkMetricName = "Framework";
        MCPRequestMetric = prodserver.mcp.internal.r1_7_1.MCPConstants.MCPMetricPrefix + ...
            prodserver.mcp.internal.r1_7_1.MCPConstants.MCPFrameworkMetricName + ...
            prodserver.mcp.internal.r1_7_1.MCPConstants.MCPMetricSuffix;
        MCPToolCallSuffix = "_Call";
        % A tools/call the server refused before invoking the tool.
        MCPToolRejectedSuffix = "_Rejected";
        % A tools/call for a tool the client can't use: uri2json, from a
        % client that didn't declare MCP Apps support.
        MCPToolRefusedSuffix = "_Refused";

        %
        % Function argument comments for the LLM
        %

        WrapTextLen = 72;   % Length at which to wrap text lines.

        NVPTag = "NVP";

        IndirectionMsg = "Refer to structuredContent for tool results.";

        OptionalGroupMsg = textwrap("Some inputs to this tool are optional " + ...
            "output locations: URLs where the server writes results. " + ...
            "Provide a writable URL to receive each output.", ...
            prodserver.mcp.internal.r1_7_1.MCPConstants.WrapTextLen);

        %
        % Comments for all externalized inputs and outputs. Each
        % externalized parameter has the appropriate comments added to its
        % description.
        %

        ByReferencePrefix = "URL pointing to the";

        ByReferenceInMsg = prodserver.mcp.internal.r1_7_1.MCPConstants.ByReferencePrefix + ...
            " input value for";

        ByReferenceOutMsg =  prodserver.mcp.internal.r1_7_1.MCPConstants.ByReferencePrefix + ...
            " output value for";

        ByReferenceContent = "The content of the URL is:"

        ByReferenceExample = ["file:///tmp/storage/data.csv", ...
            "file:///c:/tmp/storage/data.csv", ...
            "http://server/writable/resource (PUT endpoint)"];

        % Each externalized variable has an indirect schema
        ReferenceSchemaInputPrefix = "The data at this URL must be wire-encoded data per";
        ReferenceSchemaOutputPrefix = "This value never returned inline. " + ...
            "Read result from URL using scheme-appropriate method: file " + ...
            "system read for file: URLs, HTTP GET for http:// URLs and so on. " + ...
            "Data at the URL formatted per ";

        % sprintf(ReferenceSchemaLocationFormat,io,name), where name is the
        % externalized name, such as xURL and io is the input/output
        % direction, i.e. input or output.
        ReferenceSchemaLocationFormat = """$ref"": ""#/$defs/%s/%s""";

        % Maximum number of elements in a literal array. Variables larger 
        % than this are passed by reference via URLs. Wrapper generation is
        % conservative: variables must be affirmatively known to be under
        % this limit to be passed as literals.
        MaxLiteralSize = 64;

        % Call and response
        Ping = "ping";
        Pong = "pong";

        % Names of the environment variables containing the network 
        % address of the test server and the optional location of the test
        % data folder -- a test data folder may be necessary if the
        % server's file access is limited.
        TestServerEnvVar = "MW_MCP_MPS_TEST_SERVER";
        TestDataFolderEnvVar = "MW_MCP_MPS_TEST_DATA_FOLDER";

        %
        % Discovery
        %

        SignatureSchemaVersion = "1.1.0";

        % Longest caller text echo quotes, in characters.
        MaxEchoChars = 128
    end
end
