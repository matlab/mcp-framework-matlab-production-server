function writeFileBytes(file, text)
%writeFileBytes Write characters that each hold one byte (readFileBytes)
%to a file, as those bytes. The error is prodserver:mcp:CantWrite.

% Copyright 2026 The MathWorks, Inc.

    arguments
        file (1,1) string
        text char
    end
    fid = fopen(file, "w");
    if fid < 0
        error("prodserver:mcp:CantWrite", "Can't write %s.", file);
    end
    closer = onCleanup(@() fclose(fid));
    fwrite(fid, uint8(text));
end
