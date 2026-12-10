function text = readFileBytes(file)
%readFileBytes A file's bytes as characters, one per byte.
%   TEXT = readFileBytes(FILE). The renaming reads files so (renameClasses,
%   rewriteWrapper) and writes them back with writeFileBytes: the names it
%   rewrites are ASCII, so text in any encoding, UTF-8 outside the BMP
%   included, comes through unchanged. The error is prodserver:mcp:CantRead.

% Copyright 2026 The MathWorks, Inc.

    arguments
        file (1,1) string
    end
    fid = fopen(file, "r");
    if fid < 0
        error("prodserver:mcp:CantRead", "Can't read %s.", file);
    end
    closer = onCleanup(@() fclose(fid));
    text = char(fread(fid, Inf, "*uint8")');
end
