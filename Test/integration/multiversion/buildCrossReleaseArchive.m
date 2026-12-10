function [ctf, tools, dropped] = buildCrossReleaseArchive(framework, archive, outDir, release, opts)
%buildCrossReleaseArchive Build the cross-release test archive with a given
%copy of the framework.
%   [CTF, TOOLS, DROPPED] = buildCrossReleaseArchive(FRAMEWORK, ARCHIVE,
%   OUTDIR, RELEASE) builds the tools in tools/ into ARCHIVE.ctf under
%   OUTDIR, using the framework in folder FRAMEWORK, in a separate
%   matlab -batch session with only that copy on the path. RELEASE is
%   written into xvProbe's copy. TOOLS lists the tools the archive holds;
%   DROPPED lists the optional tools it doesn't, each as "tool: reason".
%
%   It uses only the build options every release since 1.3 accepts:
%   archive=, folder= and stop="Archive". A release whose build has
%   encoding= builds xvTable with "Invertible" and the rest with "JSON".
%
%   ... = buildCrossReleaseArchive(..., extra=FOLDERS, extraTools=NAMES)
%   also copies the contents of each of FOLDERS in, and builds the tools
%   NAMES from them, as the negative control does.
%
%   ... = buildCrossReleaseArchive(..., strict=TF): with TF true, the
%   default for RELEASE "current", every tool is required, and a tool that
%   doesn't build is an error. Otherwise an optional tool the release
%   can't build (1.4.0 has no table support) is dropped and reported; each
%   archive is compared only with itself, so the archives needn't hold the
%   same tools.
%
%   ... = buildCrossReleaseArchive(..., handWrapper=TF): with TF true, the
%   default for RELEASE "current", the archive also has xvHand, built with
%   its hand-written wrapper xvHandMCP, which names framework classes by
%   their plain names: build rewrites them in its copy (test spec S4a).
%   The template's xvFramework becomes the framework's namespace here.
%
%   ... = buildCrossReleaseArchive(..., frameworkIdentity=BUILD) records BUILD
%   as the archive's framework identity, through MW_MCP_TEST_FRAMEWORK_IDENTITY
%   (frameworkIdentity), which the build session inherits: a second development
%   build, with another identity, from the same tree.

% Copyright 2026 The MathWorks, Inc.

    arguments
        framework (1,1) string
        archive (1,1) string
        outDir (1,1) string
        release (1,1) string
        opts.extra (1,:) string = string.empty
        opts.extraTools (1,:) string = string.empty
        opts.strict (1,1) logical = release == "current"
        opts.frameworkIdentity (1,1) string = ""
        opts.handWrapper (1,1) logical = release == "current"
    end
    here = fileparts(mfilename("fullpath"));
    work = fullfile(outDir, archive + "_src");
    mkdir(work);
    required = ["xvAdd", "xvProbe", "xvFail", opts.extraTools];
    if opts.handWrapper
        required(end + 1) = "xvHand";
    end
    optional = ["xvTable", "xvSum"];
    if opts.strict
        required = [required, optional];
        optional = string.empty;
    end
    all = [required, optional];
    for t = setdiff(all, opts.extraTools, "stable")
        text = fileread(fullfile(here, "tools", t + ".m"));
        writelines(strrep(text, "__XV_RELEASE__", release), fullfile(work, t + ".m"));
    end
    if opts.handWrapper
        text = fileread(fullfile(here, "tools", "xvHandMCP.m"));
        writelines(strrep(text, "xvFramework.", "prodserver" + ".mcp."), ...
            fullfile(work, "xvHandMCP.m"));
    end
    for f = opts.extra
        copyfile(fullfile(f, "*"), work);
    end
    hasEncoding = contains(fileread(fullfile(framework, "+prodserver", "+mcp", "build.m")), ...
        "opts.encoding");
    folder = fullfile(outDir, archive);
    checks = fullfile(outDir, archive + "_check");
    % A script file, so no MATLAB code passes through the shell's quoting.
    lines = [
        "restoredefaultpath;"
        "addpath('" + framework + "'); addpath('" + work + "'); cd('" + work + "');"
        "tools = [""" + strjoin(all, """, """) + """]; optional = [""" + strjoin(optional, """, """) + """];"
        "useEncoding = " + string(hasEncoding) + ";"
        "enc = repmat(""JSON"", size(tools)); enc(tools == ""xvTable"") = ""Invertible"";"
        "keep = true(size(tools));"
        "for k = find(ismember(tools, optional))"
        "    try"
        "        args = {""archive"", ""xvcheck"" + k, ""folder"", fullfile('" + checks + "', string(k)), ""stop"", ""Definition""};"
        "        if useEncoding, args = [args, {""encoding"", enc(k)}]; end"
        "        prodserver.mcp.build(tools(k), args{:});"
        "    catch e"
        "        keep(k) = false;"
        "        fprintf(""XV-DROPPED %s: %s\n"", tools(k), e.message);"
        "    end"
        "end"
        "args = {""archive"", """ + archive + """, ""folder"", """ + folder + """, ""stop"", ""Archive""};"
        "if useEncoding, args = [args, {""encoding"", enc(keep)}]; end"
        "wrappers = repmat(""Auto"", 1, nnz(keep)); wrappers(tools(keep) == ""xvHand"") = ""xvHandMCP.m"";"
        "if any(tools(keep) == ""xvHand""), args = [args, {""wrapper"", wrappers}]; end"
        "prodserver.mcp.build(tools(keep), args{:});"
        "writelines(tools(keep), fullfile('" + work + "', 'tools.txt'));"
        ];
    writelines(lines, fullfile(work, "xvBuildScript.m"));
    matlab = fullfile(matlabroot, "bin", "matlab");
    log = fullfile(outDir, archive + "_build.log");
    cmd = sprintf('"%s" -batch "cd(''%s''); xvBuildScript" > "%s" 2>&1', matlab, work, log);
    if opts.frameworkIdentity ~= ""
        setenv("MW_MCP_TEST_FRAMEWORK_IDENTITY", opts.frameworkIdentity);
        restore = onCleanup(@() unsetenv("MW_MCP_TEST_FRAMEWORK_IDENTITY"));
    end
    status = system(cmd);
    clear restore
    found = dir(fullfile(folder, "**", archive + ".ctf"));
    if status ~= 0 || isempty(found) || ~isfile(fullfile(work, "tools.txt"))
        % The log is in a temporary folder that's gone by the time anyone
        % reads the failure, so its end goes into the message.
        text = "";
        if isfile(log)
            text = readlines(log);
            text = strjoin(text(max(1, end - 30):end), newline);
        end
        error("xv:Build", "Building %s with %s failed. The build log ends:\n%s", ...
            archive, framework, text);
    end
    ctf = string(fullfile(found(1).folder, found(1).name));
    tools = readlines(fullfile(work, "tools.txt"));
    tools = tools(strlength(tools) > 0)';
    text = readlines(log);
    dropped = extractAfter(text(startsWith(text, "XV-DROPPED ")), "XV-DROPPED ")';
end
