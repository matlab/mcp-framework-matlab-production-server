classdef tRewriteWrapper < matlab.unittest.TestCase
% build's rewrite of its copies of wrapper files (rewriteWrapper): the
% framework classes a wrapper names by their plain names get the names a
% renamed copy moved them to (implementation plan, slice 6). The renaming
% is passed in, so the tests run in a source tree and a renamed copy alike.
%
% The renaming script rewrites this file too, so the fixtures write the
% framework's namespace as PSMCP, which each test turns into the real one:
% a class name written out here would be renamed in a renamed copy.

% Copyright 2026 The MathWorks, Inc.

    properties (Access = private)
        Src (1,1) string = ""
        Out (1,1) string = ""
        P (1,1) string = ""         % the framework's top namespace
        Stem (1,1) string = ""      % the test's release namespace, with a dot
        Renaming struct = struct.empty
    end

    methods (TestMethodSetup)
        function folders(test)
            tmp = string(test.applyFixture( ...
                matlab.unittest.fixtures.TemporaryFolderFixture).Folder);
            test.Src = fullfile(tmp, "src");
            test.Out = fullfile(tmp, "out");
            mkdir(test.Src);
            mkdir(test.Out);
            test.P = "prodserver" + ".mcp";
            test.Stem = test.P + ".internal.r9_9_9.";
            plain = test.P + [".io.MarshallURI", ".io.uri.File"];
            test.Renaming = prodserver.mcp.internal.classRenaming(plain, ...
                test.Stem + extractAfter(plain, test.P + "."));
        end
    end

    methods (Test)
        function theEarthquakeWrapperIsRewritten(test)
            % Examples keep their plain names in a renamed copy too.
            src = fullfile(prodserver.mcp.internal.packageFolder(), ...
                "Examples", "Earthquake", "plotTrajectoriesMCP.m");
            before = fileread(src);
            copy = test.copyOf(src);
            changes = prodserver.mcp.internal.rewriteWrapper(copy, src, ...
                test.Renaming, Quiet=true);
            code = fileread(copy);
            test.verifyEqual(height(changes), 2, "Both FileURI2Path calls");
            test.verifySubstring(code, ...
                "quakeFile = " + test.Stem + "io.uri.File.FileURI2Path(quakeURL);");
            test.verifyFalse(contains(code, test.P + ".io.uri"), "No plain name left");
            test.verifyEqual(fileread(src), before, "The user's file doesn't change");
        end

        function thePeriodicNoisePatternIsRewritten(test)
            copy = test.fixture([
                "function cleanSignalMCP(noisyURL)"
                "    marshaller = PSMCP.io.MarshallURI();"
                "    noisy = deserialize(marshaller, noisyURL);"
                "end"]);
            changes = test.rewrite(copy);
            test.verifySubstring(fileread(copy), ...
                "marshaller = " + test.Stem + "io.MarshallURI();");
            test.verifyEqual(changes.Line, 2);
            test.verifyEqual(changes.From, test.P + ".io.MarshallURI");
        end

        function importsStringsAndComments(test)
            copy = test.fixture([
                "function w()"
                "    import PSMCP.io.uri.File"
                "    import PSMCP.io.*"
                "    % Uses PSMCP.io.MarshallURI."
                "    s = ""PSMCP.io.MarshallURI"";"
                "    p = PSMCP.io.uri.File.FileURI2Path(s);"
                "end"]);
            test.rewrite(copy);
            code = string(splitlines(fileread(copy)));
            test.verifyEqual(code(2), "    import " + test.Stem + "io.uri.File");
            test.verifyEqual(code(3), "    import " + test.P + ".io.* " + test.Stem + "io.*", ...
                "The namespace keeps its functions: import both");
            test.verifyEqual(code(4), "    % Uses " + test.Stem + "io.MarshallURI.");
            test.verifyEqual(code(5), "    s = """ + test.Stem + "io.MarshallURI"";");
            test.verifyEqual(code(6), "    p = " + test.Stem + "io.uri.File.FileURI2Path(s);", ...
                "A method call keeps its method");
        end

        function anUnknownNameWarns(test)
            copy = test.fixture([
                "function w()"
                "    x = PSMCP.io.NoSuchThing(1);"
                "end"]);
            test.verifyWarning(@() test.rewrite(copy), "prodserver:mcp:UnknownFrameworkName");
        end

        function knownNamesDontWarn(test)
            % A function, a namespace of functions, a moved class, and a
            % member of a class the framework keeps under its plain name
            % (a test class), in a source tree and a renamed copy alike.
            copy = test.fixture([
                "function w(x)"
                "    PSMCP.validation.mustBeText(x);"
                "    % See PSMCP.validation and PSMCP.io.MarshallURI."
                "    y = PSMCP.test.mixin.RequireSchemaTools.empty;"
                "end"]);
            test.verifyWarningFree(@() test.rewrite(copy));
        end

        function aSplitNameWarns(test)
            copy = test.fixture([
                "function w()"
                "    m = PSMCP.io. ..."
                "        MarshallURI();"
                "end"]);
            test.verifyWarning(@() test.rewrite(copy), ...
                "prodserver:mcp:FrameworkNameNotRewritten");
        end

        function noListNoChange(test)
            % A plain-named framework: a source tree, or a clone.
            copy = test.fixture([
                "function w()"
                "    m = PSMCP.io.MarshallURI();"
                "end"]);
            before = fileread(copy);
            changes = prodserver.mcp.internal.rewriteWrapper(copy, ...
                fullfile(test.Src, "w.m"), struct.empty, Quiet=true);
            test.verifyEmpty(changes);
            test.verifyEqual(fileread(copy), before);
        end

        function theUsersFileIsRefused(test)
            test.fixture(["function w()", "end"]);
            src = fullfile(test.Src, "w.m");
            test.verifyError(@() prodserver.mcp.internal.rewriteWrapper(src, src, ...
                test.Renaming, Quiet=true), "prodserver:mcp:WrapperIsSource");
        end

        function aReadOnlyCopyIsRewritten(test)
            % A copy keeps its source's attributes, so a read-only
            % wrapper gives a read-only copy.
            copy = test.fixture([
                "function w()"
                "    m = PSMCP.io.MarshallURI();"
                "end"]);
            fileattrib(copy, "-w");
            test.rewrite(copy);
            test.verifySubstring(fileread(copy), test.Stem + "io.MarshallURI");
        end

        function bytesAreKept(test)
            % CRLF line endings and UTF-8 outside the BMP come through.
            emoji = native2unicode(uint8([240 159 152 128]), "UTF-8");
            copy = test.fixture([
                "function w()"
                "    % " + emoji
                "    m = PSMCP.io.MarshallURI();"
                "end"], CRLF=true);
            before = test.bytes(copy);
            test.rewrite(copy);
            plain = uint8(char(test.P + ".io.MarshallURI"));
            renamed = uint8(char(test.Stem + "io.MarshallURI"));
            i = strfind(before, plain);
            expected = [before(1:i - 1), renamed, before(i + numel(plain):end)];
            test.verifyEqual(test.bytes(copy), expected);
        end

        function aRenamingListIsRead(test)
            names = keys(test.Renaming.Names);
            list = fullfile(test.Src, "renamed.txt");
            writelines(["# a comment", names(1) + " " + test.Renaming.Names(names(1)), ...
                "", names(2) + " " + test.Renaming.Names(names(2))], list);
            r = prodserver.mcp.internal.classRenaming(list);
            test.verifyEqual(r.Stem, test.Stem);
            test.verifyEqual(sort(keys(r.Names)), sort(names));
            test.verifyEqual(r.Spaces, test.Renaming.Spaces);
            test.verifyError(@() prodserver.mcp.internal.classRenaming( ...
                fullfile(test.Src, "none.txt"), Required=true), "prodserver:mcp:NoRenamingList", ...
                "A renamed copy without its list (release 1.7.1 review, V-15)");
            test.verifyEmpty(prodserver.mcp.internal.classRenaming( ...
                fullfile(test.Src, "none.txt")), "No list: plain names");
        end

        function aMixedRenamingIsRefused(test)
            plain = test.P + [".io.MarshallURI", ".io.uri.File"];
            new = [test.Stem + "io.MarshallURI", test.P + ".internal.r9_9_8.io.uri.File"];
            test.verifyError(@() prodserver.mcp.internal.classRenaming(plain, new), ...
                "prodserver:mcp:BadRenaming");
            test.verifyError(@() prodserver.mcp.internal.classRenaming(plain(1), ...
                test.Stem + "io.Other"), "prodserver:mcp:BadRenaming");
        end

        function buildRewritesItsCopy(test)
            % build with Earthquake's wrapper: in a renamed copy, its copy
            % names the classes where this release has them; in a source
            % tree, the copy is the file.
            root = string(prodserver.mcp.internal.packageFolder());
            example = fullfile(root, "Examples", "Earthquake");
            test.applyFixture(matlab.unittest.fixtures.PathFixture(example));
            src = fullfile(example, "plotTrajectoriesMCP.m");
            renaming = prodserver.mcp.internal.classRenaming();
            if getenv("MW_MCP_EXPECT_RENAMED") == "1"
                test.assertNotEmpty(renaming, ...
                    "MW_MCP_EXPECT_RENAMED is set, but this copy has no list of renamed classes.");
            end
            evalc("prodserver.mcp.build(""plotTrajectories"", wrapper=src, " + ...
                "folder=test.Out, stop=""Wrapper"")");
            code = fileread(fullfile(test.Out, "plotTrajectoriesMCP.m"));
            if isempty(renaming)
                test.verifyEqual(code, fileread(src));
            else
                test.verifySubstring(code, renaming.Stem + "io.uri.File.FileURI2Path(");
                test.verifyFalse(contains(code, test.P + ".io.uri"), "No plain name left");
            end
        end
    end

    methods (Access = private)
        function copy = fixture(test, lines, opts)
        %fixture Write LINES, with PSMCP for the framework's namespace, as
        %the user's w.m, and return build's copy of it.
            arguments
                test
                lines string
                opts.CRLF (1,1) logical = false
            end
            lines = replace(lines, "PSMCP", test.P);
            src = fullfile(test.Src, "w.m");
            eol = newline;
            if opts.CRLF
                eol = char([13 10]);
            end
            fid = fopen(src, "w", "n", "UTF-8");
            fwrite(fid, unicode2native(char(join(lines, eol) + eol), "UTF-8"));
            fclose(fid);
            copy = test.copyOf(src);
        end

        function copy = copyOf(test, src)
            copyfile(src, test.Out);
            [~, name, ext] = fileparts(src);
            copy = fullfile(test.Out, name + ext);
        end

        function changes = rewrite(test, copy)
            changes = prodserver.mcp.internal.rewriteWrapper(copy, ...
                fullfile(test.Src, "w.m"), test.Renaming, Quiet=true);
        end
    end

    methods (Static, Access = private)
        function b = bytes(file)
            fid = fopen(file, "r");
            b = fread(fid, Inf, "*uint8")';
            fclose(fid);
        end
    end
end
