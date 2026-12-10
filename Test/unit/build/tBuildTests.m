classdef tBuildTests < matlab.unittest.TestCase
%tBuildTests Unit tests for the example parameter in prodserver.mcp.build.

% Copyright 2026 The MathWorks, Inc.

    properties
        tempFolder
    end

    methods (TestClassSetup)
        function quietUnobserved(test)
            % build warns if any input or output has no assigned type. But
            % that's not what we're testing here, so turn off that warning.
            test.applyFixture(matlab.unittest.fixtures.SuppressedWarningsFixture( ...
                "prodserver:mcp:UnobservedParameters"));
        end
    end

    methods(TestMethodSetup)
        function setup(test)
            import matlab.unittest.fixtures.TemporaryFolderFixture
            import matlab.unittest.fixtures.PathFixture

            tfolder = TemporaryFolderFixture(WithSuffix="buildTests");
            test.applyFixture(tfolder);
            test.tempFolder = tfolder.Folder;

            test.applyFixture(...
                prodserver.mcp.test.mixin.RequireSchemaTools());
        end
    end

    methods(Test)

        function copyOverwritesReadOnly(test)
            % Copy the JSON files from +internal into the temporary folder and
            % make them read-only. Then build, twice. Make the non-edited file
            % (archive_routes.json) read-only again between the builds. This
            % replicates a user-reported error when the package installs via
            % the AddOn explorer, which sets all the installed files to
            % read-only.

            function validateBuildModification(t0,t1)
                test.verifyEqual(numel(t0),numel(t1), ...
                    "Number of file records must match");
                for n = 1:numel(t0)
                    test.verifyEqual(t0(n).name,t1(n).name, ...
                        "File names must match, record " + string(n));
                    test.verifyNotEqual(t1(n).datenum,t0(n).datenum, ...
                        "File modification time must change: "+ ...
                        string(t1(n).name));
                    test.verifyNotEqual(t1(n).bytes,0, ...
                        "File must not be empty: " + string(t1(n).name));
                end
            end

            root = prodserver.mcp.internal.packageFolder;
            srcFolder = fullfile(root, "+prodserver", "+mcp", "+internal");
            sourceFiles = dir(fullfile(srcFolder, "*_routes.json"));
            for k = 1:numel(sourceFiles)
                % copyfile won't take multiple files as source inputs.
                copyfile(fullfile(sourceFiles(k).folder, sourceFiles(k).name), test.tempFolder);
                destinationPath = fullfile(test.tempFolder, sourceFiles(k).name);

                % "touch" the file -- set them all to zero length, so we
                % can tell if the later build changed them.
                fid = fopen(destinationPath,"w");
                fclose(fid);

                % Validate zero-length
                d = dir(destinationPath);
                test.verifyEqual(d.bytes,0,"Non-empty file: " + string(d.name));
                
                % Remove write permission
                fileattrib(destinationPath, "-w"); %#ok<FILEATTRIB>

                % Make sure we can't actually modify the read-only file
                % now. The error's ID depends on the release.
                ids = ["MATLAB:table:write:FileOpenError", ...           % R2026a on
                       "MATLAB:textio:writelines:InvalidFileIdentifier"]; % R2025b
                try
                    writelines("**POOF**",destinationPath);
                    test.verifyFail("Wrote to a read-only file: " + destinationPath);
                catch e
                    test.verifyTrue(ismember(e.identifier, ids), ...
                        "Unexpected error writing a read-only file: " + e.identifier);
                end
            end

            % Get modification times of the JSON files.
            d0 = dir(fullfile(test.tempFolder,"*_routes.json"));

            % Pause to give file modification time some time to differ.
            pause(5);

            % Build should succeed
            prodserver.mcp.build("schemaComputeNoBlock", ...
                example=@() schemaComputeNoBlock(1.0, 2.0, 3.0), ...
                folder=test.tempFolder, archive="buildTestsReadOnly", ...
                stop=prodserver.mcp.internal.r1_7_1.BuildStage.Routes);

            % JSON files should have been modified by build.
            d1 = dir(fullfile(test.tempFolder,"*_routes.json"));
            validateBuildModification(d0,d1);

            % There shouldn't be an archive in the output folder
            archivePath = fullfile(test.tempFolder, "buildTestsReadOnly.ctf");
            test.verifyEqual(exist(archivePath, "file"), 0, ...
                "Archive should not exist before the archive stage");

            % All the JSON files should be writable
            for k = 1:numel(sourceFiles)
                filePath = fullfile(test.tempFolder, sourceFiles(k).name);
                test.verifyEqual(fileattrib(filePath, "+w"), true, ...
                    "JSON file should be writable"); %#ok<FILEATTRIB>
            end

            % Make archive_routes.json zero length and read-only
            archivePath = fullfile(test.tempFolder, "archive_routes.json");
            fid = fopen(archivePath, "w");
            fclose(fid);
            test.verifyEqual(dir(archivePath).bytes, 0, ...
                "archive_routes.json should be empty");
            fileattrib(archivePath, "-w"); %#ok<FILEATTRIB>

            % Going to repeat modification time test
            d0 = dir(fullfile(test.tempFolder,"*_routes.json"));
            pause(5);

            % Build again
            prodserver.mcp.build("schemaComputeNoBlock", ...
                example=@() schemaComputeNoBlock(1.0, 2.0, 3.0), ...
                folder=test.tempFolder, archive="buildTestsReadOnly", ...
                stop=prodserver.mcp.internal.r1_7_1.BuildStage.Routes);

            % JSON files should have been modified by build.
            d1 = dir(fullfile(test.tempFolder,"*_routes.json"));
            validateBuildModification(d0,d1);

            % All the JSON files should be writable
            for k = 1:numel(sourceFiles)
                filePath = fullfile(test.tempFolder, sourceFiles(k).name);
                [~,attr] = fileattrib(filePath); %#ok<FILEATTRIB>
                test.verifyEqual(attr.UserWrite, true, ...
                    "JSON file should be writable (build #2)"); 
            end
        end

        function theDefinitionRecordsTheFrameworkIdentity(test)
            % The worker guard compares it with the first archive's.
            import prodserver.mcp.internal.r1_7_1.MCPConstants
            prodserver.mcp.build("schemaComputeNoBlock", ...
                example=@() schemaComputeNoBlock(1.0, 2.0, 3.0), ...
                folder=test.tempFolder, ...
                archive="buildTestsIdentity", stop="Definition");
            def = load(fullfile(test.tempFolder, MCPConstants.DefinitionFile));
            [~, variable] = prodserver.mcp.internal.deployedFrameworkIdentity();
            test.assertTrue(isfield(def, variable), variable + " isn't saved");
            test.verifyEqual(def.(variable), prodserver.mcp.internal.frameworkIdentity());
        end

        function theSavedDefinitionHoldsNoFrameworkValues(test)
            % No value of a framework class in McpServices.mat: loading one
            % in a worker where another copy of its class was removed
            % crashed the worker (implementation plan MV-23). Each way a
            % definition reaches build: observed (example=), supplied
            % (definition=, as schema returns it) and generated from the
            % function's text; and the options that save more: import=,
            % whose matlab.io.ImportOptions are MATLAB's and allowed, and
            % app=.
            import prodserver.mcp.internal.r1_7_1.MCPConstants
            fcn = "schemaComputeNoBlock";
            example = @() schemaComputeNoBlock(1.0, 2.0, 3.0);
            app = fullfile(test.tempFolder, "app.html");
            writelines("<html><body>test</body></html>", app);
            % Generating needs an arguments block, which schemaComputeNoBlock
            % lacks, so those ways build another tool.
            withBlock = "schemaOptionalWithBlock";
            fcns = [fcn, fcn, withBlock, withBlock, withBlock];
            ways = {{"example", example}, ...
                {"definition", prodserver.mcp.schema(fcn, example)}, {}, ...
                {"import", struct("signal", delimitedTextImportOptions)}, ...
                {"app", app}};
            labels = ["example=", "definition=", "generated", "import=", "app="];
            for k = 1:numel(ways)
                folder = fullfile(test.tempFolder, "plain" + k);
                prodserver.mcp.build(fcns(k), ways{k}{:}, folder=folder, ...
                    archive="buildTestsPlain" + k, stop="Definition");
                saved = load(fullfile(folder, MCPConstants.DefinitionFile));
                [~, converted, others] = prodserver.mcp.internal.plainDefinition(saved);
                found = [converted; others];
                test.verifyEmpty(found, labels(k) + ": " + strjoin(found, newline));
                if labels(k) == "import="
                    test.verifyClass(saved.(MCPConstants.ImporterVariable).signal, ...
                        "matlab.io.text.DelimitedTextImportOptions", ...
                        "import= no longer saves its options; the test proves less.");
                end
            end
        end

        function testsGeneratesDefinition(test)
            import prodserver.mcp.internal.r1_7_1.MCPConstants

            fcn = "schemaComputeNoBlock";
            prodserver.mcp.build(fcn, ...
                example=@() schemaComputeNoBlock(1.0, 2.0, 3.0), ...
                folder=test.tempFolder, ...
                archive="buildTestsDef", stop="Definition");

            defFile = fullfile(test.tempFolder, MCPConstants.DefinitionFile);
            test.verifyEqual(exist(defFile, "file"), 2, ...
                "Definition file should exist");

            def = load(defFile);
            def = def.(MCPConstants.DefinitionVariable);
            names = cellfun(@(t)string(t.name), def.tools);
            test.verifyTrue(ismember(fcn, names), ...
                fcn + " not in definition");
        end

        function testsAndDefinitionErrors(test)
            fcn = "schemaComputeNoBlock";
            defs = prodserver.mcp.schema(fcn, ...
                @() schemaComputeNoBlock(1.0, 2.0, 3.0));

            test.verifyError(...
                @() prodserver.mcp.build(fcn, ...
                    example=@() schemaComputeNoBlock(1.0, 2.0, 3.0), ...
                    definition=defs, ...
                    folder=test.tempFolder, archive="conflict"), ...
                "prodserver:mcp:ExampleDefinitionConflict");
        end

        function testsAndWrapperErrors(test)
        % An observed definition calls the original function, so a wrapper
        % would be built into the archive and never called.
            fcn = "schemaComputeNoBlock";
            test.verifyError(...
                @() prodserver.mcp.build(fcn, ...
                    example=@() schemaComputeNoBlock(1.0, 2.0, 3.0), ...
                    wrapper="", folder=test.tempFolder, ...
                    archive="conflict", stop="Definition"), ...
                "prodserver:mcp:ExampleWrapperConflict");
        end

        function testsBuildsNoWrapper(test)
        % schemaColumnVector's (:,1) input would make the default (Auto)
        % generate a large-data wrapper. With example= it must not, and the
        % tool must call the function the definition was observed from.
            import prodserver.mcp.internal.r1_7_1.MCPConstants

            fcn = "schemaColumnVector";
            prodserver.mcp.build(fcn, ...
                example=@() schemaColumnVector((1:100)', 50), ...
                folder=test.tempFolder, ...
                archive="buildTestsNoWrapper", stop="Definition");

            test.verifyEqual(exist(fullfile(test.tempFolder, ...
                fcn + MCPConstants.WrapperFileSuffix + ".m"), "file"), 0, ...
                "No wrapper should be generated with example=");

            def = load(fullfile(test.tempFolder, MCPConstants.DefinitionFile));
            def = def.(MCPConstants.DefinitionVariable);
            test.verifyEqual(string(def.signatures.(fcn).function), fcn);
        end

        function testsEmptyNoEffect(test)
            import prodserver.mcp.internal.r1_7_1.MCPConstants

            fcn = "schemaCompute";
            prodserver.mcp.build(fcn, example=[], ...
                folder=test.tempFolder, ...
                archive="buildTestsEmpty", stop="Definition");

            defFile = fullfile(test.tempFolder, MCPConstants.DefinitionFile);
            test.verifyEqual(exist(defFile, "file"), 2, ...
                "Definition file should exist via mcpDefinition path");
        end

        function testsMultiToolBuild(test)
            import prodserver.mcp.internal.r1_7_1.MCPConstants

            fcns = ["schemaComputeNoBlock", "schemaVectorNoBlock"];
            prodserver.mcp.build(fcns, ...
                example=@() exerciseMultiTool(), ...
                folder=test.tempFolder, ...
                archive="buildTestsMulti", stop="Definition");

            defFile = fullfile(test.tempFolder, MCPConstants.DefinitionFile);
            def = load(defFile);
            def = def.(MCPConstants.DefinitionVariable);
            names = cellfun(@(t)string(t.name), def.tools);
            for n = 1:numel(fcns)
                test.verifyTrue(ismember(fcns(n), names), ...
                    fcns(n) + " not in definition");
            end
        end

        function testsEncodingPerToolBuild(test)
            % One encoding per function, as without examples. schema takes
            % only one, so it used to be given the whole vector and fail.
            import prodserver.mcp.internal.r1_7_1.MCPConstants

            fcns = ["schemaComputeNoBlock", "schemaVectorNoBlock"];
            setappdata(0, "tBuildTestsExampleRuns", 0);
            clearRuns = onCleanup(@() rmappdata(0, "tBuildTestsExampleRuns"));
            prodserver.mcp.build(fcns, ...
                example=@() exerciseCounted(), ...
                encoding=["Invertible", "JSON"], ...
                folder=test.tempFolder, ...
                archive="buildTestsEncodings", stop="Definition");
            % Observed once, then each schema built with its encoding: an
            % example with side effects must not run once per encoding.
            test.verifyEqual(getappdata(0, "tBuildTestsExampleRuns"), 1, ...
                "The examples run once");

            def = load(fullfile(test.tempFolder, MCPConstants.DefinitionFile));
            def = def.(MCPConstants.DefinitionVariable);
            tools = def.tools;
            if ~iscell(tools), tools = num2cell(tools); end
            names = cellfun(@(t) string(t.name), tools);
            invertible = tools{names == "schemaComputeNoBlock"}.inputSchema.properties;
            plain = tools{names == "schemaVectorNoBlock"}.inputSchema.properties;
            p = string(fieldnames(invertible));
            test.verifyTrue(prodserver.mcp.jsonrpc.isInvertibleSchema( ...
                invertible.(p(1))), "schemaComputeNoBlock: Invertible");
            p = string(fieldnames(plain));
            test.verifyFalse(prodserver.mcp.jsonrpc.isInvertibleSchema( ...
                plain.(p(1))), "schemaVectorNoBlock: JSON");
            test.verifyEqual(string(def.signatures.schemaComputeNoBlock.encoding), ...
                "Invertible");
            test.verifyEqual(string(def.signatures.schemaVectorNoBlock.encoding), ...
                "JSON");
        end

        function testsEncodingSizeMismatch(test)
            % One encoding for all, or one per function: anything else
            % used to misalign or index past the end.
            fcns = ["schemaComputeNoBlock", "schemaVectorNoBlock"];
            three = ["Invertible", "JSON", "JSON"];
            test.verifyError(@() prodserver.mcp.build(fcns, ...
                example=@() exerciseMultiTool(), encoding=three, ...
                folder=test.tempFolder, stop="Definition"), ...
                "prodserver:mcp:SizeMismatch");
            test.verifyError(@() prodserver.mcp.build(fcns, ...
                encoding=three, folder=test.tempFolder, stop="Definition"), ...
                "prodserver:mcp:SizeMismatch");
            test.verifyError(@() prodserver.mcp.schema(fcns, ...
                @() exerciseMultiTool(), encoding=three), ...
                "prodserver:mcp:SizeMismatch");
        end

        function restoresPath(test)
            p = path;
            prodserver.mcp.build("schemaComputeNoBlock", ...
                example=@() schemaComputeNoBlock(1.0, 2.0, 3.0), ...
                folder=test.tempFolder, ...
                archive="buildTestsPath", stop="Definition");
            test.verifyEqual(path, p);
        end

        function shadowedHandlerErrors(test)
        % Another copy of a route handler earlier on the path would be
        % built into the archive in place of this framework's.
            import matlab.unittest.fixtures.PathFixture
            shadow = fullfile(test.tempFolder, "shadow");
            pkg = fullfile(shadow, "+prodserver", "+mcp", "+internal");
            mkdir(pkg);
            writelines(["function mcpHandler()", "end"], ...
                fullfile(pkg, "mcpHandler.m"));
            test.applyFixture(PathFixture(shadow));
            test.verifyError(...
                @() prodserver.mcp.build("schemaComputeNoBlock", ...
                    folder=test.tempFolder, archive="shadowed", ...
                    stop="Definition"), ...
                "prodserver:mcp:FrameworkShadowed");
        end

        function anotherFrameworkCopyErrors(test)
        % A packaged release's classes (prodserver.mcp.internal.r<release>)
        % on the path beside this copy's, which are plain-named in a clone
        % and r<this release> in a packaged copy. An archive could mix them.
            import matlab.unittest.fixtures.PathFixture
            other = fullfile(test.tempFolder, "otherRelease");
            pkg = fullfile(other, "+prodserver", "+mcp", "+internal", "+r9_9_9");
            mkdir(pkg);
            writelines(["classdef MCPConstants", "end"], fullfile(pkg, "MCPConstants.m"));
            test.applyFixture(PathFixture(other));
            try
                prodserver.mcp.build("schemaComputeNoBlock", ...
                    folder=test.tempFolder, archive="mixed", stop="Definition");
                test.verifyFail("build didn't refuse two copies of the framework.");
            catch e
                test.verifyEqual(string(e.identifier), "prodserver:mcp:MixedFrameworkCopies", e.message);
                test.verifySubstring(e.message, "2 copies");
                test.verifySubstring(e.message, "release 9.9.9, at " + other);
            end
        end

        function shadowedResourceTool(test)
        % A user function with the same name as the built-in resource tool,
        % earlier on the path. build moves the built-in tools folder ahead
        % of it, unless that folder belongs to an installed package, which
        % build mustn't move. Then the user's function wins, and build
        % refuses to continue.
            import matlab.unittest.fixtures.PathFixture
            import prodserver.mcp.internal.r1_7_1.MCPConstants
            shadow = fullfile(test.tempFolder, "shadow");
            mkdir(shadow);
            tool = MCPConstants.ReadResourceTool;
            writelines(["function " + tool + "()", "end"], ...
                fullfile(shadow, tool + ".m"));
            test.applyFixture(PathFixture(shadow));
            build = @() prodserver.mcp.build("schemaComputeNoBlock", ...
                example=@() schemaComputeNoBlock(1.0, 2.0, 3.0), ...
                folder=test.tempFolder, archive="shadowed", ...
                stop="Definition");
            tools = fullfile(prodserver.mcp.internal.packageFolder(), ...
                "server", "tools");
            if prodserver.mcp.internal.isInstalledPackageFolder(tools)
                test.verifyError(build, "prodserver:mcp:FrameworkShadowed");
            else
                % Only the shadowing check is under test. Any other error
                % propagates and is reported as a test error.
                try
                    build();
                catch e
                    if e.identifier == "prodserver:mcp:FrameworkShadowed"
                        test.verifyFail(e.message);
                    else
                        rethrow(e);
                    end
                end
            end
        end

        function shadowedUri2json(test)
        % As shadowedResourceTool, for uri2json, which a server built with
        % an app includes.
            import matlab.unittest.fixtures.PathFixture
            import prodserver.mcp.internal.r1_7_1.MCPConstants
            shadow = fullfile(test.tempFolder, "shadow");
            mkdir(shadow);
            tool = MCPConstants.Uri2JsonTool;
            writelines(["function " + tool + "()", "end"], ...
                fullfile(shadow, tool + ".m"));
            test.applyFixture(PathFixture(shadow));
            app = fullfile(test.tempFolder, "mcp-app.html");
            writelines("<html><body>test</body></html>", app);
            build = @() prodserver.mcp.build("schemaComputeNoBlock", ...
                example=@() schemaComputeNoBlock(1.0, 2.0, 3.0), ...
                folder=test.tempFolder, archive="shadowed", ...
                stop="Definition", app=app);
            tools = fullfile(prodserver.mcp.internal.packageFolder(), ...
                "server", "tools");
            if prodserver.mcp.internal.isInstalledPackageFolder(tools)
                test.verifyError(build, "prodserver:mcp:FrameworkShadowed");
            else
                % Only the shadowing check is under test. Any other error
                % propagates and is reported as a test error.
                try
                    build();
                catch e
                    if e.identifier == "prodserver:mcp:FrameworkShadowed"
                        test.verifyFail(e.message);
                    else
                        rethrow(e);
                    end
                end
            end
        end

        function uri2jsonInCurrentFolder(test)
        % A uri2json in the current folder comes before every folder on the
        % path, the framework's too, so build stops; and the fix is to
        % change folder, not to change the path, which it isn't on.
            import matlab.unittest.fixtures.CurrentFolderFixture
            import matlab.unittest.fixtures.PathFixture
            import prodserver.mcp.internal.r1_7_1.MCPConstants
            here = fullfile(test.tempFolder, "here");
            mkdir(here);
            writelines(["function " + MCPConstants.Uri2JsonTool + "()", "end"], ...
                fullfile(here, MCPConstants.Uri2JsonTool + ".m"));
            app = fullfile(test.tempFolder, "mcp-app.html");
            writelines("<html><body>test</body></html>", app);
            % The tool's own folder, so build finds it from elsewhere.
            test.applyFixture(PathFixture(fileparts(which("schemaComputeNoBlock"))));
            test.applyFixture(CurrentFolderFixture(here));
            try
                prodserver.mcp.build("schemaComputeNoBlock", ...
                    example=@() schemaComputeNoBlock(1.0, 2.0, 3.0), ...
                    folder=test.tempFolder, archive="shadowed", ...
                    stop="Definition", app=app);
                test.verifyFail("Expected FrameworkShadowed.");
            catch e
                test.verifyEqual(e.identifier, 'prodserver:mcp:FrameworkShadowed');
                test.verifySubstring(e.message, "current folder");
                test.verifyFalse(contains(e.message, "from the MATLAB path"), ...
                    e.message);
            end
        end

    end
end

function exerciseMultiTool()
    [~,~,~] = schemaComputeNoBlock(1.0, 2.0, 3.0);
    [~,~,~] = schemaVectorNoBlock([1.0, 2.0, 3.0], 2.0);
end

function exerciseCounted()
% exerciseMultiTool, counting its runs.
    setappdata(0, "tBuildTestsExampleRuns", getappdata(0, "tBuildTestsExampleRuns") + 1);
    exerciseMultiTool();
end

