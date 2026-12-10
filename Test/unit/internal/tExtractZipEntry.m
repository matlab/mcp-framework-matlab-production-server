classdef tExtractZipEntry < matlab.unittest.TestCase
% Test prodserver.mcp.internal.extractZipEntry: one entry of a zip file,
% through the internal extractArchive under whichever name this release
% has it (R2025b's differs). The release gate runs this on every supported
% release. It also refuses an entry that would leave its folder.

% Copyright 2026 The MathWorks, Inc.

    properties
        folder
    end

    methods (TestMethodSetup)
        function makeFolder(test)
            test.folder = string(test.applyFixture( ...
                matlab.unittest.fixtures.TemporaryFolderFixture).Folder);
        end
    end

    methods (Test)

        function extractsOnlyTheEntry(test)
            root = fullfile(test.folder, "unpacked");
            mkdir(fullfile(root, "fsroot", "work"));
            writelines("wanted", fullfile(root, "fsroot", "work", "a.txt"));
            writelines("other", fullfile(root, "b.txt"));
            file = fullfile(test.folder, "z.zip");
            zip(file, ["fsroot", "b.txt"], root);
            out = fullfile(test.folder, "out");
            mkdir(out);

            prodserver.mcp.internal.extractZipEntry(file, out, "fsroot/work/a.txt");

            test.verifyEqual(readlines(fullfile(out, "fsroot", "work", "a.txt"), ...
                EmptyLineRule="skip"), "wanted");
            test.verifyFalse(isfile(fullfile(out, "b.txt")), ...
                "Only the entry: an unzip of everything means no extractArchive was found.");
        end

        function notAZipFileIsTheCallersError(test)
            file = fullfile(test.folder, "notazip.ctf");
            writelines("not a zip file", file);
            out = fullfile(test.folder, "out");
            mkdir(out);
            test.verifyError(@() prodserver.mcp.internal.extractZipEntry( ...
                file, out, "a.txt"), ?MException);
        end

        function refusesAnEntryOutsideTheFolder(test)
            % A zip slip: the entry's name would write outside OUT
            % (release 1.7.1 review, V-41). Refused before extracting, so
            % the file need not hold the entry.
            file = fullfile(test.folder, "z.zip");
            writelines("x", fullfile(test.folder, "a.txt"));
            zip(file, "a.txt", test.folder);
            out = fullfile(test.folder, "out");
            mkdir(out);
            for entry = ["fsroot/../../escaped.txt", "../a.txt", "/tmp/a.txt", ...
                    "C:/a.txt", "fsroot\..\a.txt", "fsroot/./a.txt"]
                test.verifyError(@() prodserver.mcp.internal.extractZipEntry( ...
                    file, out, entry), "prodserver:mcp:UnsafeZipEntry", entry);
            end
        end

        function safeEntryNames(test)
            safe = prodserver.mcp.internal.isSafeZipEntry([".META/manifest.xml", ...
                "fsroot/work/McpServices.mat", "fsroot/a..b/c.mat", "dir/"]);
            test.verifyEqual(safe, true(1, 4));
            unsafe = prodserver.mcp.internal.isSafeZipEntry(["", "..", "a/../b", ...
                "/a", "C:/a", "a\b", "./a", "a/" + char(0)]);
            test.verifyEqual(unsafe, false(1, 8));
        end

        function anArchiveCantPlantItsIdentityOutside(test)
            % A .ctf whose definition file's entry is named to land outside
            % the extraction folder: archiveFrameworkIdentity sees an MCP
            % archive, extracts nothing, and reports no identity. The
            % extraction folder is a tempname folder in tempdir, so "../.."
            % from it is tempdir.
            [~, planted] = fileparts(tempname);
            entry = "fsroot/../../" + planted + "/" + ...
                prodserver.mcp.internal.r1_7_1.MCPConstants.DefinitionFile;
            file = fullfile(test.folder, "crafted.ctf");
            tExtractZipEntry.writeStoredZip(file, entry, "planted");
            test.verifyEqual(prodserver.mcp.internal.zipEntries(file), entry);

            [identity, isMCP] = prodserver.mcp.internal.archiveFrameworkIdentity(file);

            test.verifyTrue(isMCP);
            test.verifyTrue(ismissing(identity));
            test.verifyFalse(isfolder(fullfile(tempdir, planted)));
        end
    end

    methods (Static, Access = private)
        function writeStoredZip(file, entry, data)
        % A zip file of one stored (uncompressed) entry, named ENTRY as
        % given, with nothing normalized: zip() would remove the "..".
            name = unicode2native(char(entry), "UTF-8");
            data = unicode2native(char(data), "UTF-8");
            u16 = @(v) typecast(uint16(v), "uint8");
            u32 = @(v) typecast(uint32(v), "uint8");
            crc = u32(tExtractZipEntry.crc32(data));
            sizes = [u32(numel(data)), u32(numel(data))];
            local = [uint8([80 75 3 4]), u16(20), u16(0), u16(0), u16(0), u16(0), ...
                crc, sizes, u16(numel(name)), u16(0), name, data];
            directory = [uint8([80 75 1 2]), u16(20), u16(20), u16(0), u16(0), ...
                u16(0), u16(0), crc, sizes, u16(numel(name)), ...
                u16(0), u16(0), u16(0), u16(0), u32(0), u32(0), name];
            last = [uint8([80 75 5 6]), u16(0), u16(0), u16(1), u16(1), ...
                u32(numel(directory)), u32(numel(local)), u16(0)];
            fid = fopen(file, "w");
            closer = onCleanup(@() fclose(fid));
            fwrite(fid, [local, directory, last], "uint8");
        end

        function c = crc32(data)
            c = uint32(intmax("uint32"));
            for b = data(:)'
                c = bitxor(c, uint32(b));
                for k = 1:8
                    if bitand(c, 1)
                        c = bitxor(bitshift(c, -1), uint32(0xEDB88320));
                    else
                        c = bitshift(c, -1);
                    end
                end
            end
            c = bitxor(c, intmax("uint32"));
        end
    end
end
