function names = zipEntries(file)
%zipEntries The names of the entries in a zip file, from its central
%directory.
%   NAMES = zipEntries(FILE) is a column of the entry names in FILE, with
%   forward slashes, as the archive records them: nothing is normalized, so
%   a name may hold ".." (isSafeZipEntry). Empty if FILE can't be read,
%   isn't a zip file, or is a ZIP64 one, which mcc writes only for archives
%   over 4 GB.

% Copyright 2026 The MathWorks, Inc.

    arguments
        file (1,1) string
    end

    names = strings(0, 1);
    fid = fopen(file, "r", "ieee-le");
    if fid < 0
        return
    end
    closer = onCleanup(@() fclose(fid));
    fseek(fid, 0, "eof");
    bytes = ftell(fid);
    % The end-of-central-directory record is the last 22 bytes, after a
    % comment of up to 65,535.
    span = min(bytes, 22 + 65535);
    fseek(fid, bytes - span, "bof");
    tail = fread(fid, span, "*uint8")';
    k = strfind(tail, uint8([80 75 5 6]));
    if isempty(k)
        return
    end
    k = k(end);
    if k + 21 > numel(tail)
        return
    end
    dirSize = double(typecast(tail(k + 12:k + 15), "uint32"));
    dirStart = double(typecast(tail(k + 16:k + 19), "uint32"));
    if dirStart == double(intmax("uint32")) || dirStart + dirSize > bytes
        return
    end
    fseek(fid, dirStart, "bof");
    entries = fread(fid, dirSize, "*uint8")';
    p = 1;
    while p + 45 <= numel(entries) && isequal(entries(p:p + 3), uint8([80 75 1 2]))
        nameLength = double(typecast(entries(p + 28:p + 29), "uint16"));
        extraLength = double(typecast(entries(p + 30:p + 31), "uint16"));
        commentLength = double(typecast(entries(p + 32:p + 33), "uint16"));
        if p + 45 + nameLength > numel(entries)
            break
        end
        names(end + 1, 1) = string(native2unicode(entries(p + 46:p + 45 + nameLength), "UTF-8")); %#ok<AGROW>
        p = p + 46 + nameLength + extraLength + commentLength;
    end
end
