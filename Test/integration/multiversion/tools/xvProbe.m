function out = xvProbe()
%xvProbe Report which worker and archive copy answered, and which framework
%classes this archive has loaded. A cross-release test tool, called over
%MCP (probeArchive; build doesn't export tools to the function execution
%API, MV-4). So each call goes through this archive's MCP handler: it
%passes the worker guard and loads framework classes, which S4 and S5
%depend on. Only the tool's own body uses no framework code.
%
%   OUT is JSON text: pid, count (a persistent call counter, which resets
%   when the worker restarts), ctfroot, release (the literal the harness
%   writes into this copy), multimcos (MW_MULTIMCOS_MODE as the worker sees
%   it) and classes (the prodserver.mcp.* classes inmem lists for this archive).

% Copyright 2026 The MathWorks, Inc.

    arguments (Output)
        out (1,1) string  % The report, as JSON text
    end
    persistent count
    if isempty(count)
        count = 0;
    end
    count = count + 1;
    r.release = "__XV_RELEASE__";
    r.pid = -1;
    try
        r.pid = matlabProcessID;
    catch
    end
    r.count = count;
    r.ctfroot = "";
    if isdeployed
        r.ctfroot = string(ctfroot);
    end
    r.multimcos = string(getenv("MW_MULTIMCOS_MODE"));
    [~, ~, C] = inmem;
    C = string(C);
    r.classes = C(startsWith(C, "prodserver.mcp."))';
    out = string(jsonencode(r));
end
