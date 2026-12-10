function response = frameworkGuard(request, opts)
%frameworkGuard The worker guard: refuse a request when another framework
%build's classes are loaded under the same names (FrameworkVersionConflict).
%   RESPONSE = frameworkGuard(REQUEST) is empty when this archive can run in
%   this worker, and otherwise the complete web handler response to send:
%   HTTP 500 with a JSON-RPC error, -32603, whose data.code is
%   "FrameworkVersionConflict".
%
%   In a worker, the first archive to load a class fixes its shape for
%   every archive (MCPInternal/multi-version/review.md, Section 5.1), so two
%   framework identities whose classes have the same names can't share one.
%   MCPConstants.FrameworkIdentity holds the first archive's build. The guard
%   compares it with this archive's own (deployedFrameworkIdentity):
%     - classes that carry the release in their names: no conflict is
%       possible, so it steps aside;
%     - no build of its own (not deployed, or no build recorded), or none
%       recorded by the archive that loaded MCPConstants first (one with no
%       definition file, such as a non-MCP archive that calls
%       prodserver.mcp.call): it can't tell, so it steps aside;
%     - MW_MULTIMCOS_MODE set, to any value: each archive has its own
%       classes, so it steps aside;
%     - MCPConstants has no FrameworkIdentity: a release before 1.7.1 loaded
%       it first. A conflict;
%     - a different build: a conflict; the same build: none.
%
%   It runs before anything else in a route handler, and uses no framework
%   class but MCPConstants, through metadata first: after a conflict, any
%   other may be another release's.
%
%   Test seams: opts.renamed, opts.own and opts.loaded (missing for an
%   MCPConstants without FrameworkIdentity) replace what it would read.

% Copyright 2026 The MathWorks, Inc.

    arguments
        request = struct()
        opts.renamed (1,1) logical = prodserver.mcp.internal.isRenamedCopy()
        opts.own (1,1) string = prodserver.mcp.internal.deployedFrameworkIdentity()
        opts.loaded (1,1) string = loadedIdentity()
        opts.multimcos (1,1) logical = isenv("MW_MULTIMCOS_MODE")
    end

    response = [];
    if opts.renamed || opts.own == "" || opts.loaded == "" || opts.multimcos
        return
    end
    loaded = opts.loaded;
    if ~ismissing(loaded) && loaded == opts.own
        return
    end

    if ismissing(loaded)
        first = "a release before 1.7.1";
        loadedValue = string(missing);   % JSON null
    else
        first = describe(loaded);
        loadedValue = loaded;
    end
    message = sprintf("This worker is running an archive built with MCP " + ...
        "framework %s, whose classes have the same names as this archive's, " + ...
        "built with %s. A worker can run only one of them until it restarts. " + ...
        "Restart the server's workers, or deploy the archives to separate " + ...
        "instances or component-isolation pools. Archives built with " + ...
        "framework releases from 1.7.1 on can share a worker.", ...
        first, describe(opts.own));

    err.code = -32603;
    err.message = char(message);
    err.data = struct("code", "FrameworkVersionConflict", ...
        "loaded", loadedValue, "archive", char(opts.own));
    body = sprintf('{"jsonrpc":"2.0","id":%s,"error":%s}', ...
        requestId(request), jsonencode(err));
    response = struct( ...
        'ApiVersion', [1 0 0], ...
        'HttpCode', 500, ...
        'HttpMessage', 'Internal Server Error', ...
        'Headers', {{'Content-Type', 'application/json'}}, ...
        'Body', unicode2native(body, 'UTF-8'));
end



function build = loadedIdentity()
% MCPConstants.FrameworkIdentity, or missing when the loaded MCPConstants has
% no such property. Its metadata first: reading a property it lacks errors.
    mc = ?prodserver.mcp.internal.r1_7_1.MCPConstants;
    build = string(missing);
    if any(strcmp({mc.PropertyList.Name}, "FrameworkIdentity"))
        build = string(prodserver.mcp.internal.r1_7_1.MCPConstants.FrameworkIdentity);
    end
end


function text = describe(build)
    if prodserver.mcp.internal.developmentIdentity(Is=build)
        text = "a development build (" + build + ")";
    else
        text = "release " + build;
    end
end


function id = requestId(request)
% The request's JSON-RPC id, as JSON text: null when it has none.
    id = 'null';
    try
        jrpc = jsondecode(native2unicode(request.Body(:)', 'UTF-8'));
        if isstruct(jrpc) && isscalar(jrpc) && isfield(jrpc, 'id') && ...
                ~isempty(jrpc.id) && (ischar(jrpc.id) || isstring(jrpc.id) || ...
                (isnumeric(jrpc.id) && isscalar(jrpc.id)))
            id = jsonencode(jrpc.id);
        end
    catch
    end
end
