classdef CrossReleaseServer < matlab.unittest.fixtures.Fixture
%CrossReleaseServer A temporary MPS instance where every archive shares one
%worker: one worker, no timed or memory-based restarts, and
%MW_MULTIMCOS_MODE unset (the CI helper startMPS sets it to 1).
%
%   It uses MATLAB's internal deployment test helper when it's installed
%   (CI), and otherwise the mps-new scripts of a MATLAB Production Server
%   installation: MW_MCP_MPS_ROOT, or the default R2026b folder. The MATLAB
%   Runtime is MW_MCP_MCR_ROOT, the installed Runtime of this MATLAB's
%   release, or
%   matlabroot. Local instances listen on MW_MCP_XV_PORT, default 9960.
%   MW_MCP_MPS_LICENSE, if set, is the instance's --license (a license file
%   or server), for an install with no license of its own.
%
%   restart(fix) stops and starts the instance, so the next request starts
%   a fresh worker with no classes loaded. deploy(fix, ctf) uploads an
%   archive, replacing one of the same name; undeploy(fix, archive) removes
%   one. Neither restarts the worker.
%
%   crashDumps(fix, since) lists the MATLAB crash dumps written since a
%   time; saveEvidence(fix, label, dumps) copies them and the instance's
%   logs under MW_MCP_XV_EVIDENCE, before teardown deletes the instance.

% Copyright 2026 The MathWorks, Inc.

    properties (SetAccess = private)
        Url (1,1) string = ""       % http://host:port
        Root (1,1) string = ""      % the instance folder
        Mode (1,1) string = ""      % "helper" or "scripts"
    end

    properties (Access = private)
        Helper = []                 % the deployment test helper, in "helper" mode
        Scripts (1,1) string = ""   % the mps-* scripts folder, in "scripts" mode
        Port (1,1) double = 9960
        SavedMode = []              % MW_MULTIMCOS_MODE before setup
    end

    properties (Constant, Access = private)
        Wait = 180                  % seconds to wait for the instance or its archives
    end

    methods

        function setup(fix)
            if isenv("MW_MULTIMCOS_MODE")
                fix.SavedMode = getenv("MW_MULTIMCOS_MODE");
            end
            % Removed, not set to 0: the variable's existence turns the mode
            % on, whatever its value, so with 0 each archive keeps its own
            % classes, the archives never clash and the negative control
            % fails (implementation plan MV-17). Unset is the default a
            % customer's instance has. unsetenv, not an empty value, which
            % on Linux leaves the variable defined.
            unsetenv("MW_MULTIMCOS_MODE");
            % mps-new makes the folder itself and refuses one that exists.
            fix.Root = string(tempname);
            toolsDir = fullfile(matlabroot, "test", "tools", "deployment");
            if isfolder(fullfile(toolsDir, "mps"))
                startWithHelper(fix, toolsDir);
            else
                startWithScripts(fix);
            end
            waitForHealth(fix);
            mainLog(fix);   % fail now, not mid-scenario, if C4 and C8 can't read it
        end

        function teardown(fix)
            try
                stop(fix);
            catch
            end
            if isempty(fix.SavedMode)
                unsetenv("MW_MULTIMCOS_MODE");
            else
                setenv("MW_MULTIMCOS_MODE", fix.SavedMode);
            end
            try
                rmdir(fix.Root, "s");
            catch
            end
        end

        function restart(fix)
            % A fresh worker: stop and start the instance.
            if fix.Mode == "helper"
                fix.Helper.restart();
            else
                stop(fix);
                runScript(fix, "mps-start", "-C """ + fix.Root + """ -f");
            end
            waitForHealth(fix);
        end

        function deploy(fix, ctf)
            % Upload CTF and wait until /api/discovery lists it. Discovery
            % runs no archive code, so waiting loads no framework class.
            arguments
                fix
                ctf (1,1) string
            end
            [~, archive] = fileparts(ctf);
            % The harness puts clashing builds on one instance on purpose,
            % which deploy warns about.
            id = "prodserver:mcp:FrameworkVersionConflict";
            was = warning("off", id);
            restore = onCleanup(@() warning(was));
            prodserver.mcp.deploy(ctf, fix.Url, verify=false);
            clear restore
            waitForArchives(fix, archive);
        end

        function undeploy(fix, archive)
            % Remove ARCHIVE, and wait until /api/discovery no longer lists it.
            arguments
                fix
                archive (1,1) string
            end
            webwrite(fix.Url + "/api/archives?ctf=" + archive, ...
                weboptions(RequestMethod="delete", Timeout=30));
            waitForArchives(fix, archive, listed=false);
        end

        function waitForArchives(fix, archives, opts)
            % Wait until /api/discovery lists every one of ARCHIVES, or,
            % with listed=false, none of them.
            arguments
                fix
                archives (1,:) string
                opts.listed (1,1) logical = true
            end
            web = weboptions(ContentType="text", Timeout=30);
            listedNow = @() all(contains(string(webread(fix.Url + "/api/discovery", web)), ...
                """" + archives + """") == opts.listed);
            if ~waitUntil(listedNow, fix.Wait)
                state = "doesn't list";
                if ~opts.listed
                    state = "still lists";
                end
                error("xv:Deploy", "Discovery %s %s after %d seconds.", state, ...
                    strjoin(archives, ", "), fix.Wait);
            end
        end

        function dumps = crashDumps(fix, since)
            % The MATLAB crash dumps (matlab_crash_dump.<pid>-<n>) written
            % since the datetime SINCE, as a column of paths. MATLAB writes
            % them to the home folder; the instance's folders and the
            % temporary folder are searched too. The instance's are gone
            % after teardown, so look while the test runs.
            home = string(getenv("HOME"));
            if ispc
                home = string(getenv("USERPROFILE"));
            end
            places = [fullfile(home, "matlab_crash_dump.*"), ...
                fullfile(string(tempdir), "matlab_crash_dump.*"), ...
                fullfile(fix.Root, "**", "matlab_crash_dump.*"), ...
                fullfile(logFolder(fix), "**", "matlab_crash_dump.*")];
            dumps = strings(0, 1);
            for p = places(strlength(places) > 0)
                for f = dir(p)'
                    if ~f.isdir && f.datenum >= datenum(since) %#ok<DATNM>
                        dumps(end + 1, 1) = fullfile(f.folder, f.name); %#ok<AGROW>
                    end
                end
            end
            dumps = unique(dumps, "stable");
        end

        function folder = saveEvidence(fix, label, dumps)
            % Copy the instance's logs (main.log and the workers') and the
            % crash dumps DUMPS to a new folder named for LABEL under
            % MW_MCP_XV_EVIDENCE, and list any core files there: they can
            % be gigabytes, so they stay where they are. Returns the
            % folder, or "" if MW_MCP_XV_EVIDENCE isn't set.
            folder = "";
            root = string(getenv("MW_MCP_XV_EVIDENCE"));
            if root == ""
                return
            end
            folder = fullfile(root, regexprep(label, "[^A-Za-z0-9_-]+", "_") + "_" + ...
                string(datetime("now", Format="HHmmss")));
            mkdir(fullfile(folder, "log"));
            copyfile(fullfile(logFolder(fix), "*"), fullfile(folder, "log"));
            for d = dumps'
                copyfile(d, folder);
            end
            cores = dir(fullfile(fix.Root, "**", "core*"));
            cores = cores(~[cores.isdir]);
            if ~isempty(cores)
                writelines(string(fullfile({cores.folder}, {cores.name})) + "  " + ...
                    [cores.bytes] + " bytes", fullfile(folder, "cores.txt"));
            end
        end

        function log = mainLog(fix)
            % The instance's main.log text. A missing or ambiguous log is
            % an error: C4 and C8 would otherwise pass unread.
            folder = logFolder(fix);
            files = dir(fullfile(folder, "main.log"));
            if numel(files) ~= 1
                error("xv:Instance", "Expected one main.log in %s; found %d.", folder, numel(files));
            end
            log = string(fileread(fullfile(files(1).folder, files(1).name)));
        end
    end

    methods (Access = protected)
        function tf = isCompatible(~, ~)
            tf = false;
        end
    end

    methods (Access = private)

        function folder = logFolder(fix)
            % In helper mode the helper says where its logs are (logsDir,
            % as runTests reads it); otherwise they're in the instance's
            % log folder.
            if fix.Mode == "helper"
                folder = string(fix.Helper.logsDir);
            else
                folder = fullfile(fix.Root, "log");
            end
        end

        function startWithHelper(fix, toolsDir)
            % Unverified on Windows desktops: this path runs in CI.
            addpath(toolsDir);
            addpath(fullfile(toolsDir, "mps"));
            fix.Mode = "helper";
            mkdir(fix.Root);
            mps = qeDeployMADSWebServer(char(fix.Root));
            mps.protocol = 'http';
            mps.mcrRoot = {matlabroot};
            mps.start();
            mps.updateConfigFile(mps.configFile, 'enable-archive-management', true);
            mps.updateConfigFile(mps.configFile, 'enable-discovery', true);
            editConfig(string(mps.configFile));
            mps.restart();
            fix.Helper = mps;
            fix.Url = regexprep(string(mps.getBrowserUrl()), "/$", "");
        end

        function startWithScripts(fix)
            fix.Mode = "scripts";
            mpsRoot = string(getenv("MW_MCP_MPS_ROOT"));
            if mpsRoot == ""
                if ispc
                    mpsRoot = "C:\Program Files\MATLAB\MATLAB Production Server\R2026b";
                else
                    mpsRoot = "/usr/local/MATLAB/MATLAB_Production_Server/R2026b";
                end
            end
            fix.Scripts = fullfile(mpsRoot, "script");
            port = str2double(getenv("MW_MCP_XV_PORT"));
            if ~isnan(port)
                fix.Port = port;
            end
            runScript(fix, "mps-new", """" + fix.Root + """");
            mcr = string(getenv("MW_MCP_MCR_ROOT"));
            if mcr == ""
                % The Runtime of the MATLAB running the test, which built the
                % archives: another release's would run them in another pool.
                mcr = fullfile(fileparts(matlabroot), "MATLAB Runtime", "R" + version("-release"));
                if ~ispc || ~isfolder(mcr)
                    mcr = string(matlabroot);
                end
            end
            config = fullfile(fix.Root, "config", "main_config");
            % By position, not regexprep, whose replacement text would treat
            % the backslashes in a Windows path as escapes.
            text = readlines(config);
            text = setOption(text, "--http", "--http " + fix.Port);
            text = setOption(text, "--mcr-root", "--mcr-root " + mcr);
            % An install with no license of its own (setup-matlab in CI)
            % names one; otherwise MPS looks in its install's licenses folder.
            license = string(getenv("MW_MCP_MPS_LICENSE"));
            if license ~= ""
                text = setOption(text, "--license", "--license " + license);
            end
            text(end + 1) = "--enable-archive-management";
            text(end + 1) = "--enable-discovery";
            writelines(text, config);
            editConfig(config);
            runScript(fix, "mps-start", "-C """ + fix.Root + """ -f");
            fix.Url = "http://localhost:" + fix.Port;
        end

        function stop(fix)
            if fix.Mode == "helper"
                fix.Helper.stop();
            elseif fix.Mode == "scripts"
                runScript(fix, "mps-stop", "-C """ + fix.Root + """ -f");
                pause(3);
            end
        end

        function runScript(fix, name, args)
            script = fullfile(fix.Scripts, name);
            if ispc
                script = script + ".cmd";
            end
            [status, out] = system("""" + script + """ " + args);
            if status ~= 0 && name ~= "mps-stop"
                error("xv:Instance", "%s failed: %s", name, out);
            end
        end

        function waitForHealth(fix)
            healthy = @() isequal(string(webread(fix.Url + "/api/health").status), "ok");
            if ~waitUntil(healthy, fix.Wait)
                error("xv:Instance", "The instance at %s isn't healthy after %d seconds.", ...
                    fix.Url, fix.Wait);
            end
        end
    end
end

function editConfig(config)
% One worker; no timed or memory-based worker restarts.
    text = readlines(config);
    text = regexprep(text, "^--num-workers .*", "--num-workers 1");
    text(startsWith(text, "--worker-restart-interval") | ...
        startsWith(text, "--worker-restart-memory-limit")) = [];
    if ~any(startsWith(text, "--num-workers"))
        text(end + 1) = "--num-workers 1";
    end
    writelines(text, config);
end

function text = setOption(text, option, line)
% Replace the first line that sets OPTION, or a commented-out one, with
% LINE, and drop any other line that sets it.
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
