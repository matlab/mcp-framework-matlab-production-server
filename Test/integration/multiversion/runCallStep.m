function [outcome, clients] = runCallStep(server, archive, step, clients, dataFile)
%runCallStep Run one step of the cross-release call set.
%   [OUTCOME, CLIENTS] = runCallStep(SERVER, ARCHIVE, STEP, CLIENTS,
%   DATAFILE) sends STEP (an element of callSetPlan) to SERVER/ARCHIVE/mcp
%   and returns its outcome as outcomeText gives it. CLIENTS is a
%   dictionary from revision to the connected client; a "connect" step adds
%   one, and a step whose revision didn't connect is recorded as skipped.
%   DATAFILE is a MAT file holding a vector x, for "<file>" arguments.
%
%   Every request is sent once: the call set includes error paths, which a
%   retry would only repeat. The exception is connect's, which the client
%   resends after a timeout with no answer, so each step waits 120 seconds,
%   longer than a crashed worker takes to exit.

% Copyright 2026 The MathWorks, Inc.

    arguments
        server (1,1) string
        archive (1,1) string
        step (1,1) struct
        clients dictionary
        dataFile (1,1) string
    end
    endpoint = server + "/" + archive + "/mcp";
    if step.method == ""
        try
            client = prodserver.mcp.internal.r1_7_1.client.Adapter.create(endpoint, protocol=step.revision);
            % The default, require="None", fails under 2025-06-18 (MV-6).
            % The timeout is the other steps': a worker that crashed can
            % take over a minute to exit (71 and 76 seconds on Linux
            % R2027b), and MPS answers the crash's 500 only then. connect
            % resends initialize after a timeout, so with its default of
            % 60 the resend reached the restarted worker and hid the
            % crash.
            client.connect(require="Tool", timeout=120);
            clients(step.revision) = {client};
            outcome = "connected";
        catch e
            outcome = outcomeText(e);
        end
        return
    end
    if ~isKey(clients, step.revision)
        outcome = "SKIPPED: " + step.revision + " didn't connect";
        return
    end
    client = clients{step.revision};
    [params, skip] = fillIn(step.params, client, dataFile);
    if skip ~= ""
        outcome = "SKIPPED: " + skip;
        return
    end
    data = struct("jsonrpc", "2.0");
    if ~isempty(fieldnames(params))
        data.params = params;
    end
    try
        % retry below 1 sends once; see the help.
        if step.method == "<none>"
            response = prodserver.mcp.internal.sendRequest(malformedRequest(client, data), ...
                client.Endpoint, retry=0.5, timeout=120, label=step.label);
        else
            data.method = step.method;
            response = client.send(data, retry=0.5, timeout=120, label=step.label);
        end
        outcome = outcomeText(response);
    catch e
        outcome = outcomeText(e);
    end
end

function [params, skip] = fillIn(params, client, dataFile)
% Replace the plan's placeholders with values known only at run time. SKIP
% says why a step can't run here (an archive that lists no resource), so
% its outcome says so instead of quietly testing something else.
    skip = "";
    if isfield(params, "uri") && params.uri == "<first listed>"
        try
            r = client.send(struct("jsonrpc", "2.0", "method", "resources/list"), retry=0.5);
            resources = r.Body.Data.result.resources;
            if iscell(resources)
                resources = resources{1};
            end
            params.uri = string(resources(1).uri);
        catch e
            skip = "no resource listed (" + e.identifier + ")";
            return
        end
    end
    if isfield(params, "arguments")
        args = params.arguments;
        for f = string(fieldnames(args))'
            if isequal(args.(f), "<file>")
                args.(f) = "file:///" + strrep(strip(dataFile, "left", "/"), "\", "/");
            end
        end
        params.arguments = args;
    end
end
