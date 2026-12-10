function response = pingHandler(request)
%pingHandler Accept <archive>/ping and return 'pong'. Makes sure the server
%is awake and responsive.
%   A deployed archive also names its build in the MATLAB-MCP-Archive-UUID
%   header (see archiveUUID), so deploy can tell it from the archive it
%   replaces: the server answers with the old one for several seconds after
%   an update. The body stays 'pong' for the callers that compare it.

% Copyright 2025-2026 The MathWorks, Inc.

    data = prodserver.mcp.internal.r1_7_1.MCPConstants.Pong;

    % The headers are extras, and only if they can be had: in a worker where
    % an earlier release loaded internal.Constants first, these constants
    % may not exist (1.4.0's has no ArchiveUUIDHeader), and the pong matters
    % more. Not guarded (frameworkGuard): ping must answer in a conflict.
    headers = {};
    try
        uuid = prodserver.mcp.internal.archiveUUID();
        if strlength(uuid) > 0
            headers = {prodserver.mcp.internal.r1_7_1.internal.Constants.ArchiveUUIDHeader, ...
                char(uuid)};
        end
    catch
    end
    % The framework identity, for a person or a test reading ping: deploy reads
    % it from discovery (frameworkIdentityHelp).
    try
        build = prodserver.mcp.internal.deployedFrameworkIdentity();
        if strlength(build) > 0
            names = 'plain';
            if prodserver.mcp.internal.isRenamedCopy()
                names = 'renamed';
            end
            headers = [headers; ...   % rows of name, value
                {prodserver.mcp.internal.r1_7_1.internal.Constants.FrameworkIdentityHeader, char(build); ...
                 prodserver.mcp.internal.r1_7_1.internal.Constants.ClassNamesHeader, names}];
        end
    catch
    end

    [code, reason] = prodserver.mcp.handler.internal.httpStatus(200);
    response = prodserver.mcp.internal.prepareResponse(code,reason,...
        ct="text/plain",body=data,headers=headers);

end
