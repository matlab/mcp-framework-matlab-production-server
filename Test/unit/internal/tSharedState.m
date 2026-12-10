classdef tSharedState < matlab.unittest.TestCase
% The framework keeps no state that every archive in an MPS worker shares.
% Renaming gives each release its own classes, so two releases' archives
% in one worker don't share a class. It can't separate anything else the
% worker process holds once for everyone: global variables, preferences
% and settings, environment variables, warning and error states, root
% appdata, the random number generator, the path and current folder,
% locked or cleared functions, and files at fixed places. Two releases in
% one worker would see each other's values of those, whatever their
% classes are named. The release gate pairs no two renamed releases
% (implementation plan, MV-34), so this scan is what keeps them from
% interfering.
%
% It reads every code file that goes into an archive, under +prodserver
% (except the test package) and server/tools, without its comments, and
% reports each use of such state. An exception names the file, the kind of
% state, how many uses were reviewed, and why they're safe: desktop-only
% code, which never runs in a worker; a change undone before the function
% returns; or state that's meant to be shared. A use beyond the count fails
% the test, so a new use in an excepted file is reviewed too. An exception
% that no longer matches its count fails as well, so the list can't go
% stale.
%
% Not scanned for:
% - persistent variables. Each archive has its own copy of every function
%   file, and a persistent variable belongs to its file, so two archives'
%   copies of a function don't share one (spike-2026-11-10.md: "method code
%   is per archive").
% - warning(STATE) with a variable. Its text can't tell a restore, which
%   is how an onCleanup undoes a change, from warning(MESSAGE); the change
%   it restores is scanned, with a string or in command form.

% Copyright 2026 The MathWorks, Inc.

    properties (Constant)
        % Kind, and a regular expression. "bare" patterns match code with
        % comments and string contents removed; "code" patterns match code
        % with comments removed, when the string is what tells. A kind may
        % have more than one row. A statement may be indented, or follow
        % another on its line after ; or ,.
        Kinds = [
            "global",       "bare", "(^|[;,])\s*global\s"
            "preference",   "bare", "\<(setpref|getpref|addpref|rmpref|ispref)\>"
            "setting",      "bare", "\<settings\s*(\(|;|,|$)"
            "environment",  "bare", "\<(setenv|unsetenv)\>"
            "random",       "bare", "\<rng\>"
            "warning",      "code", "\<warning\s*\(\s*[""'](on|off)[""']"
            "warning",      "bare", "(^|[;,])\s*warning\s+(on|off)\>"
            "last error",   "bare", "\<(lastwarn|lasterr|lasterror)\s*\(\s*[^)\s]"
            "appdata",      "bare", "\<(setappdata|getappdata|isappdata|rmappdata)\s*\(\s*(0|groot)\s*[,)]"
            "path",         "bare", "\<(addpath|rmpath|userpath|savepath|restoredefaultpath)\>|\<path\s*\("
            "folder",       "bare", "\<cd\s*\(|(^|[;,])\s*cd(\s+[^=\s]|\s*$)"
            "fixed place",  "bare", "\<(tempdir|prefdir)\>"
            "lock",         "bare", "\<(mlock|munlock)\>"
            "clear",        "bare", "\<clear\s+(functions|classes|all|java)\>"
            "clear",        "code", "\<clear\s*\(\s*[""'](functions|classes|all|java)[""']"
            "display",      "bare", "(^|[;,])\s*(format|more|diary)(\s+[A-Za-z]|\s*\(|\s*$)"
            ]

        % File (under the package folder, with any +internal/+r<release>
        % folder taken out), kind, how many uses were reviewed, and why
        % they're safe.
        Exceptions = [
            "+prodserver/+mcp/build.m", "warning", "3", ...
                "Desktop only: build runs on the desktop, never in a worker."
            "+prodserver/+mcp/build.m", "path", "1", ...
                "Desktop only: build runs on the desktop, never in a worker."
            "+prodserver/+mcp/schema.m", "path", "1", ...
                "Desktop only: schema runs on the desktop, never in a worker."
            "+prodserver/+mcp/schema.m", "folder", "4", ...
                "Desktop only: schema runs on the desktop, never in a worker."
            "+prodserver/+mcp/schema.m", "appdata", "9", ...
                "Desktop only: schema installs its observer in appdata, on the desktop."
            "+prodserver/+mcp/+internal/generateShadow.m", "fixed place", "1", ...
                "Desktop only: schema generation, never in a worker."
            "+prodserver/+mcp/+internal/prependPath.m", "path", "1", ...
                "Desktop only: build and schema's path handling."
            "+prodserver/+mcp/+internal/classifyExample.m", "path", "1", ...
                "Desktop only: schema runs the examples; an onCleanup restores the path too."
            "+prodserver/+mcp/+internal/savedFrameworkIdentity.m", "warning", "1", ...
                "Undone before it returns: an onCleanup restores the warning's state."
            "+prodserver/+mcp/+internal/sendRequest.m", "warning", "1", ...
                "Undone before it returns: an onCleanup restores the backtrace setting."
            "+prodserver/+mcp/+handler/toolServices.m", "appdata", "4", ...
                "Kept apart per archive: the key holds the archive's name, and appdata(0) " + ...
                "belongs to one deployed archive copy anyway (measured, archiveCache)."
            "+prodserver/+mcp/+io/+uri/File.m", "fixed place", "1", ...
                "Shared by design: the file: scheme's data folder is the temporary folder, " + ...
                "which every worker must find (persistRoot). It holds tools' data, not the framework's state."
            ]
    end

    properties (Access = private)
        Findings  % table: file, kind, line, text
    end

    methods (TestClassSetup)
        function scan(test)
            root = string(prodserver.mcp.internal.packageFolder());
            files = [dir(fullfile(root, "+prodserver", "**", "*.m"))
                     dir(fullfile(root, "server", "tools", "**", "*.m"))];
            file = strings(0, 1); kind = file; line = zeros(0, 1); text = file;
            for f = files'
                path = string(fullfile(f.folder, f.name));
                relative = tSharedState.relativeName(root, path);
                if startsWith(relative, "+prodserver/+mcp/+test/")
                    continue   % test support, never packaged into an archive
                end
                lines = readlines(path);
                [code, bare] = tSharedState.withoutComments(lines);
                for k = 1:size(tSharedState.Kinds, 1)
                    if tSharedState.Kinds(k, 2) == "bare"
                        subject = bare;
                    else
                        subject = code;
                    end
                    hit = find(tSharedState.matches(subject, tSharedState.Kinds(k, 3)));
                    for h = hit(:)'
                        file(end + 1, 1) = relative; %#ok<AGROW>
                        kind(end + 1, 1) = tSharedState.Kinds(k, 1); %#ok<AGROW>
                        line(end + 1, 1) = h; %#ok<AGROW>
                        text(end + 1, 1) = strtrim(lines(h)); %#ok<AGROW>
                    end
                end
            end
            % One finding per line and kind, though two rows of a kind match.
            [~, first] = unique(file + "|" + kind + "|" + line, "stable");
            test.Findings = table(file(first), kind(first), line(first), text(first), ...
                VariableNames=["file", "kind", "line", "text"]);
        end
    end

    methods (Test)

        function noSharedState(test)
            f = test.Findings;
            [allowed, reviewed] = tSharedState.allowance(f.file + "|" + f.kind);
            uses = tSharedState.usesOf(f.file + "|" + f.kind);
            report = compose("%s:%d (%s): %s", f.file, f.line, f.kind, f.text);
            beyond = allowed & uses > reviewed;
            report(beyond) = report(beyond) + compose(" [%d uses; the exception reviewed %d]", ...
                uses(beyond), reviewed(beyond));
            report = report(~allowed | beyond);
            test.verifyEmpty(report, "Code that goes into an archive uses state every " + ...
                "archive in a worker shares, which renaming can't separate:" + newline + ...
                strjoin(report, newline) + newline + "Keep the state in a class, " + ...
                "or undo the change before the function returns. If it's safe, " + ...
                "add an exception to tSharedState with the reason, or raise its count.");
        end

        function everyExceptionIsUsed(test)
            e = tSharedState.Exceptions;
            keys = e(:, 1) + "|" + e(:, 2);
            found = test.Findings.file + "|" + test.Findings.kind;
            uses = arrayfun(@(k) nnz(found == k), keys);
            stale = keys(uses < double(e(:, 3)));
            stale = compose("%s (%d uses, %s reviewed)", replace(stale, "|", " "), ...
                uses(uses < double(e(:, 3))), e(uses < double(e(:, 3)), 3));
            test.verifyEmpty(stale, "These exceptions count more uses than there are. " + ...
                "Lower the count, or remove an exception that matches nothing: " + ...
                strjoin(stale, ", "));
        end

        function exceptionsAreWellFormed(test)
            e = tSharedState.Exceptions;
            unknown = setdiff(e(:, 2), tSharedState.Kinds(:, 1));
            test.verifyEmpty(unknown, "Unknown kinds in the exceptions: " + strjoin(unknown, ", "));
            count = double(e(:, 3));
            test.verifyTrue(all(count >= 1 & count == round(count)), ...
                "Each exception's count is a whole number of uses, at least 1.");
            test.verifyEqual(numel(unique(e(:, 1) + "|" + e(:, 2))), size(e, 1), ...
                "One exception per file and kind.");
        end

        function theScanSeesEachKind(test)
            % Each pattern finds its own kind of state in a line of code,
            % at the start of a line, indented, or after another statement,
            % and not in a comment or a string.
            samples = [
                "global",       "global counter"
                "preference",   "setpref(""mcp"", ""x"", 1)"
                "setting",      "s = settings();"
                "setting",      "s = settings;"
                "environment",  "setenv(""X"", ""1"");"
                "environment",  "unsetenv(""X"");"
                "random",       "rng(7);"
                "warning",      "warning(""off"", ""MATLAB:x"");"
                "warning",      "warning off MATLAB:x"
                "last error",   "lastwarn("""");"
                "appdata",      "setappdata(0, ""k"", v);"
                "appdata",      "v = getappdata(groot, ""k"");"
                "path",         "addpath(folder);"
                "folder",       "cd(folder);"
                "folder",       "cd .."
                "fixed place",  "f = fullfile(tempdir, ""x"");"
                "lock",         "mlock"
                "clear",        "clear functions"
                "clear",        "clear(""functions"")"
                "display",      "format long"
                ];
            for k = 1:size(samples, 1)
                for line = [samples(k, 2), "    " + samples(k, 2), "x = 1; " + samples(k, 2)]
                    test.verifyEqual(tSharedState.kindsIn(line), samples(k, 1), ...
                        "The scan should see " + samples(k, 1) + " in: " + line);
                end
                test.verifyEmpty(tSharedState.kindsIn("x = 1; % " + samples(k, 2)), ...
                    "The scan should ignore a comment: " + samples(k, 2));
            end
            for line = ["msg = ""call rng or setenv"";", "    format = """";", ...
                    "    cd = 3;", "    v = getappdata(fig, ""k"");", "    w = lastwarn;", ...
                    "    warning(""MCP:x"", ""off by one"");", ...
                    "    settings = caps.Extensions{key};", "function settings = extension(caps, id)"]
                test.verifyEmpty(tSharedState.kindsIn(line), "No shared state in: " + line);
            end
            test.verifyEmpty(tSharedState.kindsIn("s = x'; % setenv"), ...
                "A transpose isn't a string's start.");
            test.verifyEmpty(tSharedState.kindsIn(["%{"; "setenv(""X"", ""1"")"; "%}"]), ...
                "The scan should ignore a block comment.");
        end

        function aRenamedFileHasItsPlainName(test)
            test.verifyEqual(tSharedState.relativeName("/t", ...
                "/t/+prodserver/+mcp/+internal/+r1_7_1/+io/+uri/File.m"), "+prodserver/+mcp/+io/+uri/File.m");
            test.verifyEqual(tSharedState.relativeName("/t", ...
                "/t/+prodserver/+mcp/+internal/sendRequest.m"), "+prodserver/+mcp/+internal/sendRequest.m");
        end
    end

    methods (Static, Access = private)

        function [allowed, reviewed] = allowance(keys)
        % Whether each "file|kind" in KEYS has an exception, and how many
        % uses it reviewed.
            e = tSharedState.Exceptions;
            [allowed, at] = ismember(keys, e(:, 1) + "|" + e(:, 2));
            reviewed = zeros(size(keys));
            reviewed(allowed) = double(e(at(allowed), 3));
        end

        function uses = usesOf(keys)
        % How many times each of KEYS occurs in KEYS.
            [~, ~, group] = unique(keys);
            counts = accumarray(group(:), 1);
            uses = reshape(counts(group), size(keys));
        end

        function kinds = kindsIn(lines)
        % The kinds of state the scan reports in LINES, a column of text.
            [code, bare] = tSharedState.withoutComments(lines(:));
            kinds = strings(0, 1);
            for k = 1:size(tSharedState.Kinds, 1)
                if tSharedState.Kinds(k, 2) == "bare"
                    subject = bare;
                else
                    subject = code;
                end
                if any(tSharedState.matches(subject, tSharedState.Kinds(k, 3)))
                    kinds(end + 1, 1) = tSharedState.Kinds(k, 1); %#ok<AGROW>
                end
            end
            kinds = unique(kinds, "stable");
        end

        function tf = matches(lines, pattern)
        % Which of LINES, a column of text, PATTERN matches.
            tf = ~cellfun(@isempty, regexp(cellstr(lines), pattern, "once"));
        end

        function name = relativeName(root, path)
        % PATH under ROOT, with / separators and without a renamed copy's
        % +internal/+r<release> folder, so an exception names a file the
        % same way in the source tree and in a renamed copy.
            name = replace(extractAfter(path, strlength(root)), "\", "/");
            name = regexprep(name, "^/+", "");
            [~, anyFolder] = prodserver.mcp.internal.releaseNamespace(Form="folder");
            plainRoot = "+" + replace(prodserver.mcp.internal.releaseNamespace(Form="root"), ".", "/+");
            name = replace(name, textBoundary("start") + anyFolder + "/", plainRoot + "/");
        end

        function [code, bare] = withoutComments(lines)
        % CODE is LINES without comments; BARE is CODE without the contents
        % of its strings. Block comments (%{ ... %} on lines of their own)
        % and continuation comments (... text) go too.
            code = lines;
            bare = lines;
            inBlock = 0;
            for k = 1:numel(lines)
                trimmed = strtrim(lines(k));
                if trimmed == "%{"
                    inBlock = inBlock + 1;
                end
                if inBlock > 0
                    if trimmed == "%}"
                        inBlock = inBlock - 1;
                    end
                    code(k) = "";
                    bare(k) = "";
                    continue
                end
                [code(k), bare(k)] = tSharedState.splitLine(lines(k));
            end
        end

        function [code, bare] = splitLine(line)
        % One line's code before its comment, and the same with each
        % string's contents removed. A ' starts a string unless it follows
        % what could be transposed: a name, a number, a closing bracket, a
        % dot or another quote.
            c = char(line);
            keep = true(size(c));   % characters of code
            inside = false(size(c));   % characters inside a string
            quote = '';
            for i = 1:numel(c)
                if isempty(quote)
                    if c(i) == '%'
                        keep(i:end) = false;
                        break
                    elseif i + 2 <= numel(c) && strcmp(c(i:i+2), '...')
                        keep(i:end) = false;
                        break
                    elseif c(i) == '"'
                        quote = '"';
                    elseif c(i) == ''''
                        before = strtrim(c(1:i-1));
                        if isempty(before) || ~any(before(end) == ['a':'z' 'A':'Z' '0':'9' '_)]}.''"'])
                            quote = '''';
                        end
                    end
                elseif c(i) == quote
                    if i < numel(c) && c(i+1) == quote
                        inside(i+1) = true;   % a doubled quote stays inside
                        c(i+1) = ' ';
                    else
                        quote = '';
                    end
                else
                    inside(i) = true;
                end
            end
            code = string(c(keep));
            b = c;
            b(inside) = ' ';
            bare = string(b(keep));
        end
    end
end
