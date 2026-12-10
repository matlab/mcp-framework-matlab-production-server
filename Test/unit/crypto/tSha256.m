classdef tSha256 < matlab.unittest.TestCase
% prodserver.mcp.crypto.sha256 and toHex, which identify a development
% build of the framework (frameworkIdentity, implementation plan MV-27). The two
% tests are feature/externalize's (tStoreTag), unchanged.

% Copyright 2026 The MathWorks, Inc.

    methods (Test)

        function sha256MatchesTheNISTVectors(test)
            vectors = struct( ...
                "in", {"", "abc", "abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq"}, ...
                "out", {"e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855", ...
                        "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad", ...
                        "248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1"});
            % Both implementations: .NET on Windows (auto), and plain MATLAB.
            for method = ["auto", "matlab"]
                for v = vectors
                    d = prodserver.mcp.crypto.sha256(uint8(char(v.in)), method=method);
                    test.verifyEqual(prodserver.mcp.crypto.toHex(d), v.out, method + ": " + v.in);
                end
            end
        end

        function sha256HandlesEveryPaddingBoundary(test)
            % 55, 56 and 64 bytes cross the one-block and two-block boundaries.
            % A million 'a's is the long NIST vector; 1000 'a's checks a
            % multi-block message against a known digest.
            d = prodserver.mcp.crypto.sha256(uint8(repmat('a', 1, 1000)), method="matlab");
            test.verifyEqual(prodserver.mcp.crypto.toHex(d), ...
                "41edece42d63e8d9bf515a9ba6932e1c20cbc9f5a5d134645adb5db1b9737ea3");
            % The digests of n zero bytes, from Python's hashlib.
            known = dictionary([55 56 63 64 65], [ ...
                "02779466cdec163811d078815c633f21901413081449002f24aa3e80f0b88ef7", ...
                "d4817aa5497628e7c77e6b606107042bbba3130888c5f47a375e6179be789fbb", ...
                "c7723fa1e0127975e49e62e753db53924c1bd84b8ac1ac08df78d09270f3d971", ...
                "f5a5fd42d16a20302798ef6ed309979b43003d2320d9f0e8ea9831a92759fb4b", ...
                "98ce42deef51d40269d542f5314bef2c7468d401ad5d85168bfab4c0108f75f7"]);
            for n = keys(known)'
                d = prodserver.mcp.crypto.sha256(zeros(1, n, "uint8"), method="matlab");
                test.verifyEqual(prodserver.mcp.crypto.toHex(d), known(n), "length " + n);
            end
        end
    end
end
