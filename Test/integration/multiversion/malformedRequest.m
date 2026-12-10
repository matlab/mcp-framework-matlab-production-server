function request = malformedRequest(client, data)
%malformedRequest The HTTP request for a JSON-RPC message with no method.
%   REQUEST = malformedRequest(CLIENT, DATA) returns a POST carrying DATA,
%   which has no "method" field, with CLIENT's headers for its revision.
%   Under 2025-06-18 that's CLIENT's own request (session header included).
%   The 2026-07-28 client adds an Mcp-Method header from the method, so it
%   can't build this request at all: there REQUEST carries the standard MCP
%   POST headers and the revision's protocol header, so the malformed
%   message reaches the server instead of failing in the client.

% Copyright 2026 The MathWorks, Inc.

    arguments
        client (1,1) prodserver.mcp.internal.r1_7_1.client.Adapter
        data (1,1) struct
    end
    assert(~isfield(data, "method"), "xv:Malformed", "DATA must have no method.");
    if ~isfield(data, "id")
        data.id = client.nextId();
    end
    try
        request = client.buildRequest(data);
        return
    catch
    end
    headers = [prodserver.mcp.internal.mcpPostHeaders(), client.protocolHeaders()];
    body = matlab.net.http.MessageBody();
    body.Payload = uint8(char(prodserver.mcp.jsonrpc.encodeMessage(data)));
    request = matlab.net.http.RequestMessage('POST', headers, body);   % char: a string is read as a RequestLine
end
