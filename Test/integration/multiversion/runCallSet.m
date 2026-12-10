function outcomes = runCallSet(server, archive, tools, dataFile)
%runCallSet Run an archive's whole call set, in order.
%   OUTCOMES = runCallSet(SERVER, ARCHIVE, TOOLS, DATAFILE) runs every step
%   of callSetPlan(TOOLS) against SERVER/ARCHIVE/mcp and returns a struct
%   array with fields step and outcome. tCrossRelease uses it for the S1
%   reference; S2 and S3 interleave two archives step by step instead.

% Copyright 2026 The MathWorks, Inc.

    arguments
        server (1,1) string
        archive (1,1) string
        tools (1,:) string
        dataFile (1,1) string
    end
    plan = callSetPlan(tools);
    clients = dictionary(string.empty, cell.empty);
    outcomes = struct("step", {}, "outcome", {});
    for k = 1:numel(plan)
        [outcome, clients] = runCallStep(server, archive, plan(k), clients, dataFile);
        outcomes(end + 1) = struct("step", plan(k).label, "outcome", outcome); %#ok<AGROW>
    end
    disconnectAll(clients);
end
