function [theNum,theDen] = CRNumDen( theExpr )
    % [Num,Den] = CRNumDen( Expr ): Numerator and denominator polynomials of a
    % symbolic rational expression. In GNU Octave, numden does not combine
    % nested fractions (e.g., 1/R + 1/(L*s) stays as is), so the whole
    % expression is first normalized with SymPy cancel(together(...)).
    % CRCat and associated software is licensed under the MIT open software
    % license. See the file LICENSE.TXT in the main directory.

    if exist('OCTAVE_VERSION','builtin')
        [theNum,theDen] = pycall_sympy__( ...
            ['n, d = sp.fraction(sp.cancel(sp.together(_ins[0])));' ...
             'return sp.expand(n), sp.expand(d)'],sym(theExpr) );
    else
        [theNum,theDen] = numden( theExpr );
        theNum = simplify( theNum );
        theDen = simplify( theDen );
    end % if exist

end % CRNumDen
