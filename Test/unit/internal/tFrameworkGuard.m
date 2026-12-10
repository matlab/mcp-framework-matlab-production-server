classdef tFrameworkGuard < matlab.unittest.TestCase
% The worker guard (frameworkGuard) and the identities it compares
% (deployedFrameworkIdentity, frameworkIdentity, MCPConstants.FrameworkIdentity). Two
% archives in one worker can't be had here, so the seams stand in for what
% the guard would read: whether the classes are renamed, this archive's
% build, the first archive's, and MW_MULTIMCOS_MODE. The cross-release
% test's S5 runs it in a real worker.

% Copyright 2026 The MathWorks, Inc.

    methods (Test)

        % When it steps aside

        function theSameBuildPasses(test)
            test.verifyEmpty(guard("dev-aaa", "dev-aaa"));
            test.verifyEmpty(guard("1.7.1", "1.7.1"));
        end

        function renamedClassesPass(test)
            % They share no names with another release: no conflict.
            test.verifyEmpty(guard("dev-aaa", "dev-bbb", renamed=true));
            test.verifyEmpty(guard("1.7.1", missing, renamed=true));
        end

        function noBuildOfItsOwnPasses(test)
            % Not deployed, or an archive with no build recorded.
            test.verifyEmpty(guard("", "dev-bbb"));
        end

        function noBuildOfTheFirstLoadersPasses(test)
            % The archive that loaded MCPConstants first recorded no build
            % (release 1.7.1 review, V-43): unknown, as for its own, and
            % not a conflict with an empty name in its message.
            test.verifyEmpty(guard("dev-aaa", ""));
            test.verifyEmpty(guard("1.7.1", ""));
        end

        function multiMCOSModePasses(test)
            % Each archive has its own classes.
            test.verifyEmpty(guard("dev-aaa", "dev-bbb", multimcos=true));
        end

        function onTheDesktopItStepsAside(test)
            % Not deployed: no build of its own, whatever is on the path.
            test.verifyEqual(prodserver.mcp.internal.deployedFrameworkIdentity(), "");
            test.verifyEqual(prodserver.mcp.internal.r1_7_1.MCPConstants.FrameworkIdentity, "");
            test.verifyEmpty(prodserver.mcp.internal.frameworkGuard(request(1)));
        end

        % When it refuses

        function anotherDevelopmentBuildConflicts(test)
            r = guard("dev-aaa", "dev-bbb");
            [code, body] = answer(test, r);
            test.verifyEqual(code, 500);
            test.verifyEqual(body.jsonrpc, '2.0');
            test.verifyEqual(body.error.code, -32603);
            test.verifyEqual(body.error.data.code, 'FrameworkVersionConflict');
            test.verifyEqual(body.error.data.loaded, 'dev-bbb');
            test.verifyEqual(body.error.data.archive, 'dev-aaa');
            test.verifySubstring(body.error.message, "a development build (dev-bbb)");
            test.verifySubstring(body.error.message, "built with a development build (dev-aaa)");
            test.verifySubstring(body.error.message, "Restart the server's workers");
        end

        function anOlderReleaseConflicts(test)
            % An MCPConstants with no FrameworkIdentity: 1.6.0 or earlier.
            [~, body] = answer(test, guard("dev-aaa", missing));
            test.verifySubstring(body.error.message, ...
                "built with MCP framework a release before 1.7.1");
            test.verifyEmpty(body.error.data.loaded);   % null
        end

        function aReleaseBeforeADevelopmentBuildConflicts(test)
            [~, body] = answer(test, guard("dev-aaa", "1.7.1"));
            test.verifySubstring(body.error.message, "framework release 1.7.1");
        end

        % The response

        function itEchoesTheRequestId(test)
            [~, body] = answer(test, guard("dev-a", "dev-b", request=request(7)));
            test.verifyEqual(body.id, 7);
            [~, body] = answer(test, guard("dev-a", "dev-b", request=request("x-1")));
            test.verifyEqual(body.id, 'x-1');
        end

        function withNoIdTheIdIsNull(test)
            for r = {request([]), struct("Body", uint8('not json')), struct()}
                g = guard("dev-a", "dev-b", request=r{1});
                text = native2unicode(g.Body, "UTF-8");
                test.verifySubstring(text, '"id":null');
            end
        end

        function theResponseIsJSON(test)
            r = guard("dev-a", "dev-b");
            test.verifyEqual(r.ApiVersion, [1 0 0]);
            test.verifyEqual(r.Headers, {'Content-Type', 'application/json'});
            test.verifyClass(r.Body, "uint8");
        end

        % The identities

        function theVariableIsNamed(test)
            [~, variable] = prodserver.mcp.internal.deployedFrameworkIdentity();
            test.verifyEqual(variable, "mcpFrameworkIdentity");
        end

        function aDevelopmentBuildIsWrittenAndRecognisedOneWay(test)
            % One function writes and recognises the form (review,
            % robustness 5): deploy and the guard rely on telling it apart.
            id = prodserver.mcp.internal.developmentIdentity("877b7e0957d18fc2");
            test.verifyEqual(id, "dev-877b7e0957d18fc2");
            test.verifyEqual(prodserver.mcp.internal.developmentIdentity( ...
                Is=[id, "1.7.1", string(missing), ""]), [true, false, false, false]);
        end

        function deployedFrameworkIdentityReadsTheDefinitionFile(test)
            % It can't name MCPConstants, so it writes the name out; the two
            % must agree (review, robustness 7).
            [~, ~, file] = prodserver.mcp.internal.deployedFrameworkIdentity();
            test.verifyEqual(file, prodserver.mcp.internal.r1_7_1.MCPConstants.DefinitionFile);
        end

        function aSavedBuildIsReadOrMissing(test)
            folder = string(test.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder);
            [~, variable] = prodserver.mcp.internal.deployedFrameworkIdentity();
            with = fullfile(folder, "with.mat");
            s.(variable) = "dev-aaa";
            save(with, "-struct", "s");
            without = fullfile(folder, "without.mat");
            other = 1; save(without, "other");
            notMat = fullfile(folder, "not.mat");
            writelines("not a MAT-file", notMat);
            test.verifyEqual(prodserver.mcp.internal.savedFrameworkIdentity(with, variable), "dev-aaa");
            for f = [without, notMat, fullfile(folder, "absent.mat")]
                test.verifyTrue(ismissing(prodserver.mcp.internal.savedFrameworkIdentity(f, variable)), f);
            end
            test.verifyWarningFree(@() prodserver.mcp.internal.savedFrameworkIdentity(without, variable));
        end

        function thisFrameworkHasAnIdentity(test)
            root = string(prodserver.mcp.internal.packageFolder());
            if prodserver.mcp.internal.isRenamedCopy()
                test.verifyEqual(prodserver.mcp.internal.frameworkIdentity(root), ...
                    prodserver.mcp.internal.r1_7_1.MCPConstants.ServerVersion);
                return
            end
            id = prodserver.mcp.internal.frameworkIdentity(root);
            test.verifyNotEmpty(regexp(id, "^dev-[0-9a-f]{16}$", "once"), id);
            test.verifyEqual(prodserver.mcp.internal.frameworkIdentity(root + filesep), id, ...
                "A trailing separator");
        end

        function theSameFilesAreTheSameBuildWhereverTheyAre(test)
            % No git: two copies in different folders, neither a clone.
            test.assumeFalse(prodserver.mcp.internal.isRenamedCopy(), "A renamed copy is its release.");
            a = writeFramework(test, ["+mcp/A.m", "+mcp/+io/B.m"], ["a", "b"]);
            b = writeFramework(test, ["+mcp/+io/B.m", "+mcp/A.m"], ["b", "a"]);
            test.verifyEqual(prodserver.mcp.internal.frameworkIdentity(a), ...
                prodserver.mcp.internal.frameworkIdentity(b));
        end

        function anyChangeIsAnotherBuild(test)
            test.assumeFalse(prodserver.mcp.internal.isRenamedCopy(), "A renamed copy is its release.");
            base = prodserver.mcp.internal.frameworkIdentity( ...
                writeFramework(test, ["+mcp/A.m", "+mcp/B.m"], ["a", "b"]));
            changed = prodserver.mcp.internal.frameworkIdentity( ...
                writeFramework(test, ["+mcp/A.m", "+mcp/B.m"], ["a", "c"]));
            moved = prodserver.mcp.internal.frameworkIdentity( ...
                writeFramework(test, ["+mcp/A.m", "+mcp/+io/B.m"], ["a", "b"]));
            added = prodserver.mcp.internal.frameworkIdentity( ...
                writeFramework(test, ["+mcp/A.m", "+mcp/B.m", "+mcp/C.m"], ["a", "b", ""]));
            test.verifyNotEqual(changed, base, "a file's contents");
            test.verifyNotEqual(moved, base, "a file's place");
            test.verifyNotEqual(added, base, "another file");
        end

        function lineEndingsDontMatter(test)
            % A Windows checkout converts LF to CRLF; it's the same build.
            test.assumeFalse(prodserver.mcp.internal.isRenamedCopy(), "A renamed copy is its release.");
            lf = writeFramework(test, "+mcp/A.m", "one" + newline + "two");
            crlf = writeFramework(test, "+mcp/A.m", "one" + char([13 10]) + "two");
            test.verifyEqual(prodserver.mcp.internal.frameworkIdentity(crlf), ...
                prodserver.mcp.internal.frameworkIdentity(lf));
        end

        function theTestSettingReplacesIt(test)
            test.assumeFalse(prodserver.mcp.internal.isRenamedCopy(), ...
                "A renamed copy is its release.");
            test.applyFixture(matlab.unittest.fixtures.EnvironmentVariableFixture( ...
                "MW_MCP_TEST_FRAMEWORK_IDENTITY", "dev-xvtest"));
            test.verifyEqual(prodserver.mcp.internal.frameworkIdentity(), "dev-xvtest");
        end
    end
end

function root = writeFramework(test, files, contents)
% A folder holding +prodserver/FILES (paths below +prodserver, / separated)
% with CONTENTS, written as bytes exactly.
    root = string(test.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder);
    for k = 1:numel(files)
        file = fullfile(root, "+prodserver", files(k));
        folder = fileparts(file);
        if ~isfolder(folder)
            mkdir(folder);
        end
        fid = fopen(file, "w");
        fwrite(fid, unicode2native(char(contents(k)), "UTF-8"));
        fclose(fid);
    end
end

function r = guard(own, loaded, opts)
    arguments
        own (1,1) string
        loaded (1,1) string
        opts.renamed (1,1) logical = false
        opts.multimcos (1,1) logical = false
        opts.request = request(1)
    end
    r = prodserver.mcp.internal.frameworkGuard(opts.request, renamed=opts.renamed, ...
        own=own, loaded=loaded, multimcos=opts.multimcos);
end

function r = request(id)
    jrpc = struct("jsonrpc", "2.0", "method", "tools/list");
    if ~isempty(id)
        jrpc.id = id;
    end
    r = struct("Method", "POST", "Path", "/xv/mcp", ...
        "Body", unicode2native(jsonencode(jrpc), "UTF-8"));
end

function [code, body] = answer(test, r)
    test.assertNotEmpty(r, "The guard let the request through.");
    code = r.HttpCode;
    body = jsondecode(native2unicode(r.Body, "UTF-8"));
end
