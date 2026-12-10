function s = xvHandMCP(xURL)
%xvHandMCP Sum the vector x in the MAT file at a file: URL. The
%hand-written wrapper of xvHand (test spec S4a): it names framework classes
%by their plain names, as a user's wrapper does, and build rewrites its
%copy for the release.
%
%   A template: buildCrossReleaseArchive writes the framework's namespace
%   where this says xvFramework. Written out here, the renaming script would
%   rename the names itself, and build would have nothing left to rewrite.

% Copyright 2026 The MathWorks, Inc.

    arguments (Input)
        xURL (1,1) string  % file: URL of a MAT file holding a vector x
    end
    arguments (Output)
        s (1,1) double  % The sum of the values
    end
    file = xvFramework.io.uri.File.FileURI2Path(xURL);
    assert(isfile(file), "xv:NoFile", "No file at %s.", file);
    marshaller = xvFramework.io.MarshallURI();
    x = deserialize(marshaller, xURL);
    s = xvHand(x{1});
end
