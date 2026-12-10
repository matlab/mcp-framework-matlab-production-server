function tf = isSafeZipEntry(entry)
%isSafeZipEntry Whether a zip entry's name stays inside the folder it's
%extracted to.
%   TF = isSafeZipEntry(ENTRY) is true when ENTRY is a relative name with
%   forward slashes and no "." or ".." part: not empty, no leading "/", no
%   drive ("C:"), no backslash, no NUL. Extracting an entry named
%   "fsroot/../../x/McpServices.mat" writes outside the folder (a "zip
%   slip"), and neither the internal extractArchive nor unzip refuses it.
%   ENTRY may be an array; TF has its size.

% Copyright 2026 The MathWorks, Inc.

    arguments
        entry string
    end

    tf = strlength(entry) > 0 & ~startsWith(entry, "/") & ...
        ~contains(entry, ["\", ":", char(0)]);
    for k = find(tf(:))'
        parts = split(entry(k), "/");
        tf(k) = ~any(parts == "." | parts == "..");
    end
end
