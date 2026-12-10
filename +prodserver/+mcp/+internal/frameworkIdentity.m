function id = frameworkIdentity(root)
%frameworkIdentity The framework identity that archives built now carry, for the
%worker guard (frameworkGuard).
%   ID = frameworkIdentity(ROOT) for the framework in folder ROOT is:
%     - its release ("1.7.1") when its classes carry the release in their
%       names: they can't clash with another release's;
%     - otherwise "dev-<hash>", 16 hexadecimal digits of the SHA-256 of
%       the framework's files: one line per file under ROOT/+prodserver,
%       sorted, holding its path from ROOT and the SHA-256 of its bytes,
%       each CRLF read as LF. Two such copies can share a worker only if
%       their files are the same, wherever each copy is: a clone, a zip, a
%       vendored folder. Any change makes a new identity, even one that
%       wouldn't clash, such as a method body's.
%   It needs no git and no other tool (implementation plan MV-27).
%
%   MW_MCP_TEST_FRAMEWORK_IDENTITY, if set, replaces the "dev-" identity. The
%   cross-release test uses it to build with a second development identity.

% Copyright 2026 The MathWorks, Inc.

    arguments
        root (1,1) string = prodserver.mcp.internal.packageFolder()
    end

    if prodserver.mcp.internal.isRenamedCopy()
        id = prodserver.mcp.internal.r1_7_1.MCPConstants.ServerVersion;
        return
    end
    test = string(getenv("MW_MCP_TEST_FRAMEWORK_IDENTITY"));
    if test ~= ""
        id = test;
        return
    end
    root = regexprep(root, "[\\/]+$", "");
    files = dir(fullfile(root, "+prodserver", "**", "*"));
    files = files(~[files.isdir]);
    lines = strings(numel(files), 1);
    for k = 1:numel(files)
        file = fullfile(files(k).folder, files(k).name);
        relative = replace(extractAfter(string(file), strlength(root) + 1), "\", "/");
        lines(k) = relative + " " + contentDigest(file);
    end
    digest = prodserver.mcp.crypto.toHex(prodserver.mcp.crypto.sha256( ...
        unicode2native(char(join(sort(lines), newline)), "UTF-8")));
    id = prodserver.mcp.internal.developmentIdentity(extractBefore(digest, 17));
end

function d = contentDigest(file)
% FILE's SHA-256 in hexadecimal, each CRLF read as LF, so a Windows
% checkout that converts line endings gives what a Linux one does.
    fid = fopen(file, "r");
    if fid < 0
        error("prodserver:mcp:FrameworkIdentity", "Can't read %s to identify the framework.", file);
    end
    closer = onCleanup(@() fclose(fid));
    bytes = fread(fid, [1 Inf], "*uint8");
    clear closer
    if numel(bytes) > 1
        bytes(find(bytes(1:end-1) == 13 & bytes(2:end) == 10)) = []; %#ok<FNDSB>
    end
    d = prodserver.mcp.crypto.toHex(prodserver.mcp.crypto.sha256(bytes));
end
