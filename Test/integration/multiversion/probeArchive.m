function report = probeArchive(server, archive)
%probeArchive Call an archive's xvProbe tool.
%   REPORT = probeArchive(SERVER, ARCHIVE) returns xvProbe's report as a
%   struct: release, pid, count, ctfroot, multimcos and classes (a string
%   row). It calls xvProbe over MCP, because build doesn't export tools to
%   the function execution API, so call it after the archive's call set:
%   the MCP request path loads framework classes.

% Copyright 2026 The MathWorks, Inc.

    arguments
        server (1,1) string
        archive (1,1) string
    end
    text = prodserver.mcp.call(server + "/" + archive + "/mcp", "xvProbe");
    report = jsondecode(char(text));
    report.classes = reshape(string(report.classes), 1, []);
    report.release = string(report.release);
    report.ctfroot = string(report.ctfroot);
    report.multimcos = string(report.multimcos);
end
