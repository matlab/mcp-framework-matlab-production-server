function extractZipEntry(file, out, entry)
%extractZipEntry Extract one entry of the zip file FILE into the folder OUT.
%   extractZipEntry(FILE, OUT, ENTRY) extracts ENTRY, its name in the zip
%   file with forward slashes (".META/manifest.xml"), to OUT/ENTRY. unzip
%   extracts every file, which takes time and space in proportion to the
%   archive's size; the internal extractArchive that unzip calls extracts
%   the one entry.
%
%   That extractArchive's name differs by release: R2026a moved it out of
%   the core.builtin namespace R2025b has. This tries each, and where
%   neither exists, unzips everything. Any other error, such as FILE not
%   being a zip file, is the caller's.
%
%   ENTRY must stay inside OUT (isSafeZipEntry): a name with ".." would
%   write outside it, and neither extractor refuses one. The error is
%   prodserver:mcp:UnsafeZipEntry. Where it unzips everything, it first
%   checks every entry's name the same way.

% Copyright 2026 The MathWorks, Inc.

    arguments
        file (1,1) string
        out (1,1) string
        entry (1,1) string
    end
    if ~prodserver.mcp.internal.isSafeZipEntry(entry)
        unsafe(file, entry);
    end
    names = ["matlab.io.internal.archive.extractArchive", ...          % R2026a on
             "matlab.io.internal.archive.core.builtin.extractArchive"]; % R2025b
    for name = names
        try
            % char only, and the entry's name with forward slashes: a
            % string, or a backslash, extracts nothing.
            feval(name, char(file), char(out), 'zip', {char(entry)}, char.empty);
            return
        catch e
            if e.identifier ~= "MATLAB:UndefinedFunction"
                rethrow(e);
            end
        end
    end
    entries = prodserver.mcp.internal.zipEntries(file);
    bad = entries(~prodserver.mcp.internal.isSafeZipEntry(entries));
    if ~isempty(bad)
        unsafe(file, bad(1));
    end
    unzip(file, out);
end

function unsafe(file, entry)
    error("prodserver:mcp:UnsafeZipEntry", "The archive %s has an entry, " + ...
        "%s, that would be written outside the folder it's extracted to. " + ...
        "It wasn't extracted. Rebuild the archive with prodserver.mcp.build.", ...
        file, entry);
end
