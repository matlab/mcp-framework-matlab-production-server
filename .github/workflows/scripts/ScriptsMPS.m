classdef ScriptsMPS < handle
%ScriptsMPS An MPS instance made and run with MPS's own scripts (mps-new,
%mps-start, mps-stop), for startMPS where MATLAB's internal deployment test
%helper isn't installed: a setup-matlab install, in the release gate.
%
%   mps = ScriptsMPS(folder) makes a new instance in FOLDER, which must not
%   exist, with archive management, discovery and metrics on.
%   start(mps) starts it; stop(mps) stops it; getBrowserUrl(mps) is its
%   URL. mps.logsDir and dispLogFiles(mps) are its logs, as runTests reads
%   them from the helper.
%
%   The scripts are MW_MCP_MPS_ROOT's (the release gate sets it from the
%   install). The instance listens on MW_MCP_XV_PORT (the gate picks a
%   free one), default 9961. Its Runtime is MW_MCP_MCR_ROOT, or else
%   matlabroot. MW_MCP_MPS_LICENSE, if set, is its --license.

% Copyright 2026 The MathWorks, Inc.

    properties (SetAccess = private)
        logsDir (1,1) string = ""
        Root (1,1) string = ""
        Port (1,1) double = 9961
    end

    properties (Access = private)
        Scripts (1,1) string = ""
    end

    methods
        function mps = ScriptsMPS(folder)
            mpsRoot = string(getenv("MW_MCP_MPS_ROOT"));
            assert(mpsRoot ~= "", "ScriptsMPS:NoRoot", ...
                "No MATLAB deployment test helper, and MW_MCP_MPS_ROOT isn't set: " + ...
                "set it to the MATLAB Production Server folder that holds script/mps-new.");
            mps.Scripts = fullfile(mpsRoot, "script");
            port = str2double(getenv("MW_MCP_XV_PORT"));
            if ~isnan(port)
                mps.Port = port;
            end
            mps.Root = string(folder);
            mps.logsDir = fullfile(mps.Root, "log");
            run(mps, "mps-new", """" + mps.Root + """");

            mcr = string(getenv("MW_MCP_MCR_ROOT"));
            if mcr == ""
                mcr = string(matlabroot);
            end
            config = fullfile(mps.Root, "config", "main_config");
            text = readlines(config);
            text = setOption(text, "--http", "--http " + mps.Port);
            text = setOption(text, "--mcr-root", "--mcr-root " + mcr);
            license = string(getenv("MW_MCP_MPS_LICENSE"));
            if license ~= ""
                text = setOption(text, "--license", "--license " + license);
            end
            text(end + 1 : end + 3) = ["--enable-archive-management"; ...
                "--enable-discovery"; "--enable-metrics"];
            writelines(text, config);
        end

        function start(mps)
            run(mps, "mps-start", "-C """ + mps.Root + """ -f");
        end

        function stop(mps)
            run(mps, "mps-stop", "-C """ + mps.Root + """ -f");
        end

        function url = getBrowserUrl(mps)
            url = "http://localhost:" + mps.Port;
        end

        function dispLogFiles(mps)
            files = dir(fullfile(mps.logsDir, "*.log"));
            for f = files'
                fprintf("----- %s -----\n%s\n", f.name, ...
                    fileread(fullfile(f.folder, f.name)));
            end
        end
    end

    methods (Access = private)
        function run(mps, name, args)
            script = fullfile(mps.Scripts, name);
            if ispc
                script = script + ".cmd";
            end
            [status, out] = system("""" + script + """ " + args);
            if status ~= 0 && name ~= "mps-stop"
                error("ScriptsMPS:Script", "%s failed: %s", name, out);
            end
        end
    end
end

function text = setOption(text, option, line)
% Replace the first line that sets OPTION, or a commented-out one, with
% LINE, and drop any other line that sets it. By position, not regexprep,
% whose replacement would treat a Windows path's backslashes as escapes.
    sets = startsWith(text, option + " ");
    commented = ~cellfun(@isempty, regexp(text, "^#\s*" + option + " ", "once"));
    k = find(sets, 1);
    if isempty(k)
        k = find(commented, 1);
    end
    if isempty(k)
        text(end + 1) = line;
        return
    end
    text(k) = line;
    sets(k) = false;
    text(sets) = [];
end
