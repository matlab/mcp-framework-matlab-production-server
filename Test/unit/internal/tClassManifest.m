classdef tClassManifest < matlab.unittest.TestCase
% Every class in +prodserver has exactly one entry in
% scripts/package/classManifest.json, and every entry names a class. The
% packaging step renames each "rename" class per release, so two framework
% releases never share a class name in an MPS worker; a class with no entry
% would ship under its plain name.

% Copyright 2026 The MathWorks, Inc.

    properties (Access = private)
        Classes (1,:) string     % classes found in +prodserver
        Listed (1,:) string      % classes named in the manifest
        Kinds (1,:) string       % their kinds, in the same order
        Whys (1,:) string        % their reasons, "" when absent
    end

    methods (TestClassSetup)
        function readManifestAndSources(test)
            root = string(prodserver.mcp.internal.packageFolder());
            test.Classes = findClasses(fullfile(root, "+prodserver"));
            % The manifest's own reader, the one packaging uses.
            package = fullfile(root, "scripts", "package");
            test.applyFixture(matlab.unittest.fixtures.PathFixture(package));
            [test.Listed, test.Kinds, test.Whys] = readClassManifest( ...
                fullfile(package, "classManifest.json"));
        end
    end

    methods (Test)

        function everyClassHasAnEntry(test)
            missing = setdiff(test.Classes, test.Listed);
            test.verifyEmpty(missing, "These classes have no entry in " + ...
                "scripts/package/classManifest.json. Add each one, with kind " + ...
                """rename"" unless it's desktop-only or test support: " + ...
                strjoin(missing, ", "));
        end

        function everyEntryNamesAClass(test)
            extra = setdiff(test.Listed, test.Classes);
            test.verifyEmpty(extra, "These manifest entries name no class in " + ...
                "+prodserver. Remove or correct them: " + strjoin(extra, ", "));
        end

        function eachClassIsListedOnce(test)
            [names, ~, k] = unique(test.Listed);
            repeated = names(accumarray(k(:), 1) > 1);
            test.verifyEmpty(repeated, "Listed more than once: " + strjoin(repeated, ", "));
        end

        function kindsAreKnown(test)
            unknown = unique(test.Kinds(~ismember(test.Kinds, ["rename", "desktop", "test"])));
            test.verifyEmpty(unknown, "Unknown kinds: " + strjoin(unknown, ", "));
        end

        function testKindIsExactlyTheTestPackage(test)
            inTestPackage = startsWith(test.Listed, "prodserver.mcp.test.");
            wrong = test.Listed(inTestPackage ~= (test.Kinds == "test"));
            test.verifyEmpty(wrong, "Kind ""test"" is for prodserver.mcp.test.* " + ...
                "and nothing else: " + strjoin(wrong, ", "));
        end

        function desktopEntriesSayWhy(test)
            silent = test.Listed(test.Kinds == "desktop" & strlength(strtrim(test.Whys)) == 0);
            test.verifyEmpty(silent, "A desktop class must say why it never " + ...
                "loads in a worker: " + strjoin(silent, ", "));
        end

        function onlyDesktopCodeNamesDesktopClasses(test)
            % A desktop class keeps its plain name in every release, so it
            % must never load in a worker: two releases' copies would clash
            % there. Only the desktop code listed here may name one. A file
            % added to the list must never run in a worker. Listing who may,
            % rather than the folders that run in a worker, means a new
            % worker folder is covered without anyone remembering it.
            root = string(prodserver.mcp.internal.packageFolder());
            allowed = fullfile(root, "+prodserver", "+mcp", ["metrics.m", "+metrics"]);
            uses = desktopClassUses(fullfile(root, "+prodserver"), ...
                test.Listed(test.Kinds == "desktop"), allowed);
            test.verifyEmpty(uses, "Only desktop code may name a desktop " + ...
                "class; these files may run in a worker:" + newline + ...
                strjoin("    " + uses, newline));
        end

        function findsDesktopClassUsesInCodeOnly(test)
            % The scan itself: a use by full name and by import are found;
            % comments and allowed folders aren't.
            folder = string(test.applyFixture( ...
                matlab.unittest.fixtures.TemporaryFolderFixture).Folder);
            pkg = fullfile(folder, "+p");
            mkdir(fullfile(pkg, "+ok"));
            writelines(["function a", "x = p.d.K.One;", "end"], fullfile(pkg, "a.m"));
            writelines(["function b", "import p.d.*", "end"], fullfile(pkg, "b.m"));
            writelines(["function c", "% p.d.K, in a comment", "%{", "p.d.K", "%}", ...
                "y = 1; % and p.d.K after code", "end"], fullfile(pkg, "c.m"));
            writelines(["function e", "x = p.d.K.One;", "end"], fullfile(pkg, "+ok", "e.m"));
            uses = desktopClassUses(pkg, "p.d.K", fullfile(pkg, "+ok"));
            test.verifyEqual(uses, [fullfile(pkg, "a.m") + ":2: p.d.K"; ...
                fullfile(pkg, "b.m") + ":2: import p.d.*"]);
        end

        function findsClassesAndOnlyClasses(test)
            % The scan itself: a class file and a function file whose comments
            % mention classdef.
            folder = string(test.applyFixture( ...
                matlab.unittest.fixtures.TemporaryFolderFixture).Folder);
            pkg = fullfile(folder, "+p", "+q");
            mkdir(pkg);
            writelines(["% A class.", "", "classdef C", "end"], fullfile(pkg, "C.m"));
            writelines(["function f", "% not a classdef", "end"], fullfile(pkg, "f.m"));
            writelines(["%{", "classdef inside a block comment", "%}", ...
                "function g", "end"], fullfile(pkg, "g.m"));
            test.verifyEqual(findClasses(fullfile(folder, "+p")), "p.q.C");
        end

    end
end

function names = findClasses(packageRoot)
% The class name of every .m file under PACKAGEROOT whose first statement
% is classdef. Old-style @-folder classes aren't supported by the manifest.
    files = dir(fullfile(packageRoot, "**", "*.m"));
    names = strings(1, 0);
    top = fileparts(packageRoot);
    for k = 1:numel(files)
        path = string(fullfile(files(k).folder, files(k).name));
        if ~startsWithClassdef(readlines(path))
            continue
        end
        relative = extractAfter(path, strlength(top) + 1);
        parts = split(erase(relative, ".m"), filesep)';
        assert(~any(startsWith(parts, "@")), "tClassManifest:ClassFolder", ...
            "Old-style class folders aren't supported: %s", path);
        names(end + 1) = strjoin(erase(parts, "+"), "."); %#ok<AGROW>
    end
    names = sort(names);
end

function tf = startsWithClassdef(lines)
% True if the first statement, after blank lines and comments, is classdef.
    inBlock = false;
    for k = 1:numel(lines)
        s = strtrim(lines(k));
        if inBlock
            inBlock = s ~= "%}";
            continue
        end
        if s == "%{"
            inBlock = true;
        elseif s ~= "" && ~startsWith(s, "%")
            tf = ~isempty(regexp(s, "^classdef\>", "once"));
            return
        end
    end
    tf = false;
end

function uses = desktopClassUses(packageRoot, classes, allowed)
% Each line of code in the .m files under PACKAGEROOT, outside the files and
% folders ALLOWED, that names one of CLASSES or imports their namespace, as
% "file:line: name". Comments, including a comment after code and block
% comments, don't count.
    uses = strings(0, 1);
    namespaces = unique(regexprep(classes, "\.[^.]*$", ""));   % p.d.K -> p.d
    files = dir(fullfile(packageRoot, "**", "*.m"));
    for k = 1:numel(files)
        path = string(fullfile(files(k).folder, files(k).name));
        if any(path == allowed | startsWith(path, allowed + filesep))
            continue
        end
        lines = readlines(path);
        inBlock = false;
        for n = 1:numel(lines)
            s = strtrim(lines(n));
            if inBlock
                inBlock = s ~= "%}";
                continue
            end
            if s == "%{"
                inBlock = true;
                continue
            end
            code = codeOf(s);
            for c = classes
                if contains(code, c)
                    uses(end + 1, 1) = path + ":" + n + ": " + c; %#ok<AGROW>
                end
            end
            for ns = namespaces
                if startsWith(code, "import " + ns + ".")
                    uses(end + 1, 1) = path + ":" + n + ": " + code; %#ok<AGROW>
                end
            end
        end
    end
end

function code = codeOf(line)
% LINE without its comment: the text before the first % outside a string.
    code = line;
    quote = "";
    for i = 1:strlength(line)
        ch = extractBetween(line, i, i);
        if quote ~= ""
            if ch == quote
                quote = "";
            end
        elseif ch == """" || (ch == "'" && (i == 1 || ~matches(extractBetween(line, i - 1, i - 1), ...
                lettersPattern | digitsPattern | ")" | "]" | "}" | "." | "'")))
            quote = ch;
        elseif ch == "%"
            code = strtrim(extractBefore(line, i));
            return
        end
    end
end
