classdef tEarlierClassNames < matlab.unittest.TestCase
% No namespace or function of the framework has the name of a class in a
% release with plain class names (v1.0.0 to v1.7.0). Renaming moves this
% release's classes under prodserver.mcp.internal.r<release>, but
% functions and namespaces keep their plain names. A namespace
% prodserver.mcp.X hides an earlier release's class prodserver.mcp.X in a
% worker that runs archives of both, and that release's archives fail
% (implementation plan, MV-34; release review V-5). A function at that
% name may shadow it the same way. The names to keep free are a fixed
% list, scripts/package/earlierClasses.txt.
%
% Runs in the source tree and in a renamed copy alike.

% Copyright 2026 The MathWorks, Inc.

    properties (Access = private)
        Root (1,1) string = ""
        Earlier (:,1) string
    end

    methods (TestClassSetup)
        function readList(test)
            test.Root = string(prodserver.mcp.internal.packageFolder());
            lines = strtrim(readlines(fullfile(test.Root, "scripts", "package", ...
                "earlierClasses.txt"), EmptyLineRule="skip"));
            test.Earlier = lines(~startsWith(lines, "#"));
        end
    end

    methods (Test)

        function theListIsWhole(test)
            % A few names every plain-named release had, and nothing else.
            test.verifyGreaterThan(numel(test.Earlier), 50);
            % Built from pieces, so a renamed copy keeps the plain names.
            p = "prodserver.mcp" + ".";   % renameClasses:ok
            test.verifyTrue(all(ismember([p + "MCPConstants"; ...
                p + "io.MarshallURI"; p + "io.Scheme"], test.Earlier)));
            test.verifyTrue(all(startsWith(test.Earlier, "prodserver.mcp.")), ...
                "Every entry is a framework class's dotted name.");
            test.verifyEqual(numel(unique(test.Earlier)), numel(test.Earlier), "No duplicates.");
        end

        function noNamespaceOrFunctionTakesAnEarlierClassName(test)
            [spaces, functions] = tEarlierClassNames.namesUnder( ...
                fullfile(test.Root, "+prodserver"), "prodserver");
            taken = [spaces(ismember(spaces, test.Earlier)) + " (a namespace)"
                     functions(ismember(functions, test.Earlier)) + " (a function)"];
            test.verifyEmpty(taken, "These have the name a class had in a release " + ...
                "before 1.7.1, so in a worker that also runs that release's archives, " + ...
                "they hide its class and its archives fail: " + strjoin(taken, ", ") + ...
                ". Choose another name (scripts/package/earlierClasses.txt lists them).");
        end

        function theScanFindsANamespaceAndAFunction(test)
            % The scan reads folders as namespaces and function files as
            % functions, and skips a class file.
            root = string(test.applyFixture( ...
                matlab.unittest.fixtures.TemporaryFolderFixture).Folder);
            mkdir(fullfile(root, "+prodserver", "+mcp", "+io", "+Scheme"));
            writelines(["function f()", "end"], fullfile(root, "+prodserver", "+mcp", "+io", "MarshallURI.m"));
            writelines(["classdef K", "end"], fullfile(root, "+prodserver", "+mcp", "K.m"));
            [spaces, functions] = tEarlierClassNames.namesUnder( ...
                fullfile(root, "+prodserver"), "prodserver");
            p = "prodserver.mcp" + ".";   % renameClasses:ok
            test.verifyTrue(ismember(p + "io.Scheme", spaces));
            test.verifyTrue(ismember(p + "io.MarshallURI", functions));
            test.verifyFalse(ismember("prodserver.mcp.K", functions), "A class isn't a function.");
        end
    end

    methods (Static, Access = private)
        function [spaces, functions] = namesUnder(folder, name)
        % The dotted names of the namespaces and function files in FOLDER,
        % the namespace NAME, and below it.
            spaces = strings(0, 1);
            functions = strings(0, 1);
            for d = dir(folder)'
                if d.isdir && startsWith(d.name, "+")
                    inner = name + "." + extractAfter(string(d.name), 1);
                    [s, f] = tEarlierClassNames.namesUnder(fullfile(folder, d.name), inner);
                    spaces = [spaces; inner; s]; %#ok<AGROW>
                    functions = [functions; f]; %#ok<AGROW>
                elseif ~d.isdir && endsWith(d.name, ".m") && ...
                        ~tEarlierClassNames.isClass(fullfile(folder, d.name))
                    functions(end + 1, 1) = name + "." + extractBefore(string(d.name), ".m"); %#ok<AGROW>
                end
            end
        end

        function tf = isClass(file)
        % Whether FILE's first line of code starts a classdef.
            lines = strtrim(readlines(file));
            lines = lines(strlength(lines) > 0 & ~startsWith(lines, "%"));
            tf = ~isempty(lines) && startsWith(lines(1), "classdef");
        end
    end
end
