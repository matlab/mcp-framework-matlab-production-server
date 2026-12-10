classdef tCheckArchive < matlab.unittest.TestCase
% checkArchive (scripts/package) finds framework classes an archive
% shouldn't hold: plain-named classes of the manifest, and another release's
% classes. These tests run it on zip files laid out as a deployable archive
% is (fsroot/<component>/+prodserver/...), with a small manifest of made-up
% classes (prodserver.mcp.zz.*).

% Copyright 2026 The MathWorks, Inc.

    properties (Access = private)
        Work (1,1) string = ""
        Manifest (1,1) string = ""
    end

    properties (Constant, Access = private)
        Own = "+prodserver/+mcp/+internal/+r9_9_9/"
    end

    methods (TestClassSetup)
        function setUp(test)
            root = string(prodserver.mcp.internal.packageFolder());
            test.applyFixture(matlab.unittest.fixtures.PathFixture( ...
                fullfile(root, "scripts", "package")));
            test.Work = string(test.applyFixture( ...
                matlab.unittest.fixtures.TemporaryFolderFixture).Folder);
            test.Manifest = writeManifest(fullfile(test.Work, "manifest.json"), ...
                "prodserver.mcp.zz.Widget");
        end
    end

    methods (Test)

        function anArchiveOfOneReleasePasses(test)
            [p, classes] = test.check("clean", [test.Own + "MCPConstants.m", ...
                test.Own + "+zz/Widget.m", "+prodserver/+mcp/+zz/helper.m"]);
            test.verifyEmpty(p);
            test.verifyEqual(classes, ["prodserver.mcp.internal.r9_9_9.MCPConstants"
                "prodserver.mcp.internal.r9_9_9.zz.Widget"]);
        end

        function aPlainNamedClassIsFound(test)
            p = test.check("plain", [test.Own + "MCPConstants.m", "+prodserver/+mcp/+zz/Widget.m"]);
            test.verifyEqual(p, "prodserver.mcp.zz.Widget: a rename class under its plain name");
        end

        function desktopAndTestClassesAreFound(test)
            p = test.check("desktop", [test.Own + "MCPConstants.m", ...
                "+prodserver/+mcp/+zz/Panel.m", "+prodserver/+mcp/+zz/Probe.m"]);
            test.verifyEqual(sort(p), ["prodserver.mcp.zz.Panel: a desktop class under its plain name"
                "prodserver.mcp.zz.Probe: a test class under its plain name"]);
        end

        function anotherReleasesClassIsFound(test)
            p = test.check("other", [test.Own + "MCPConstants.m", ...
                "+prodserver/+mcp/+internal/+r1_6_9/MCPConstants.m"]);
            test.verifyEqual(p, "prodserver.mcp.internal.r1_6_9.MCPConstants: another release's class");
        end

        function aFunctionThatStartsWithRIsNotARelease(test)
            % prodserver.mcp.internal.readUTF8 starts "internal.r".
            p = test.check("readUTF8", [test.Own + "MCPConstants.m", ...
                "+prodserver/+mcp/+internal/readUTF8.m"]);
            test.verifyEmpty(p);
        end

        function anArchiveWithoutTheReleasesClassesFails(test)
            p = test.check("none", "+prodserver/+mcp/+zz/helper.m");
            test.verifySubstring(join(p, newline), ...
                "prodserver.mcp.internal.r9_9_9.MCPConstants is missing");
        end

        function aRenamedCopysManifestWorks(test)
            % renameClasses rewrites the manifest too, so in a renamed copy
            % it names the renamed classes; the plain names still count.
            renamed = writeManifest(fullfile(test.Work, "renamed.json"), ...
                "prodserver.mcp.internal.r9_9_9.zz.Widget");
            ctf = makeArchive(fullfile(test.Work, "renamedManifest"), ...
                [test.Own + "MCPConstants.m", "+prodserver/+mcp/+zz/Widget.m"]);
            p = checkArchive(ctf, "9.9.9", Manifest=renamed);
            test.verifyEqual(p, "prodserver.mcp.zz.Widget: a rename class under its plain name");
        end

        function onlyMFilesCount(test)
            p = test.check("yaml", [test.Own + "MCPConstants.m", "+prodserver/+mcp/+zz/Widget.yaml"]);
            test.verifyEmpty(p);
        end
    end

    methods (Access = private)
        function [p, classes] = check(test, name, files)
            ctf = makeArchive(fullfile(test.Work, name), files);
            [p, classes] = checkArchive(ctf, "9.9.9", Manifest=test.Manifest);
        end
    end
end

function file = writeManifest(file, widget)
%writeManifest A manifest of a rename class (WIDGET, by its plain or renamed
%name), a desktop class and a test class.
    m = struct("classes", {{ ...
        struct("class", widget, "kind", "rename"), ...
        struct("class", "prodserver.mcp.zz.Panel", "kind", "desktop", "why", "fixture"), ...
        struct("class", "prodserver.mcp.zz.Probe", "kind", "test", "why", "fixture")}});
    writelines(jsonencode(m), file);
end

function ctf = makeArchive(folder, files)
%makeArchive A zip file laid out as a deployable archive, holding FILES
%(relative to the folder above +prodserver) and a routes file.
    entries = ["fsroot/.META/.prodserver/routes/routes.json", "fsroot/comp/" + files];
    for e = entries
        p = fullfile(folder, "tree", e);
        if ~isfolder(fileparts(p))
            mkdir(fileparts(p));
        end
        writelines("% fixture", p);
    end
    ctf = fullfile(folder, "fixture.ctf");
    zip(ctf, "fsroot", fullfile(folder, "tree"));
    if isfile(ctf + ".zip")
        movefile(ctf + ".zip", ctf);
    end
end
