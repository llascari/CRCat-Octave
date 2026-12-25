function theSym = CRSymNum( theValues )
    % Sym = CRSymNum( Values ): Numeric values to use in subs. In GNU Octave,
    % sym(double) uses a short rational approximation (for example
    % 4.0185432995603225 becomes 3034/755, an error of 6e-8), so numeric
    % values are converted exactly instead. In MATLAB, Values are returned
    % unchanged because MATLAB's conversion is already accurate.
    % CRCat and associated software is licensed under the MIT open software
    % license. See the file LICENSE.TXT in the main directory.

    if exist( 'OCTAVE_VERSION','builtin' ) && isnumeric( theValues )
        theSym = sym( theValues,'f' );
    else
        theSym = theValues;
    end % if exist

end % CRSymNum
