function [theResult,theNum,theDen] = CREval2(theNumCoef,theDenCoef,theFreq)
    % Evaluate a rational complex polynomial. Result is vpa. jcr10mar2017
    % [Result,Num,Den] = CREval(NumCoef,DenCoef,Freq);
    % Result = sum n over 1..N ( NumCoef(n)*(i*2pi*Freq)^(N-n) ) /
    %          sum m over 1..M ( DenCoef(m)*(i*2pi*Freq)^(M-m) )
    % where i = sqrt(-1).
    % NumCoef and DenCoef are usually passed as vpa.
    % Result, Num and Den returned as vpa. Would be a good idea to convert
    % Result to double if making extensive use of it.
    % The may be imaginary frequency or pure real, both OK.
    % Num and Den are returned for error metric evaluation, if desired.
    % JCR23Feb2023
    % CRCat and associated software is licensed under the MIT open software
    % license. See the file LICENSE.TXT in the main directory.
    
    if length(theFreq) < 1 || (length(theNumCoef) < 1 && length(theDenCoef) < 1)
        theResult = []; % No data to work with.
        theNum = 0.0;
        theDen = 0.0;
        return;
    end

    if length(theNumCoef) < 1
        theResult = zeros(1,length(theFreq)); % No numerator, open circuit.
        theNum = 0.0;
        theDen = 1.0;
        return;
    end

    if  length(theDenCoef) < 1
        theResult = inf(1,length(theFreq)); % No denominator, short circuit.
        theNum = 1.0;
        theDen = 0.0;
        return;
    end

    % Make sure aFreqjw is imaginary radian frequency with zero real part
    % no matter if it was passed as pure real or pure imaginary.
    if max( real(theFreq) ) < 1e-30
        aFreqjw = 2*pi*theFreq;
    elseif max( imag(theFreq) ) < 1e-30
        aFreqjw = 2*pi*1j*theFreq;
    else
        error('Freq must be pure real or pure imaginary.')
    end % if max
    
    aIsOctave = exist('OCTAVE_VERSION','builtin') ~= 0;

    if aIsOctave && ( isa(theNumCoef,'sym') || isa(theDenCoef,'sym') )
        % Multiprecision coefficients (from CRFit): evaluate all frequencies in
        % one mpmath call; element-wise sym arithmetic is far too slow.
        [theResult,theNum,theDen] = EvalMP( theNumCoef,theDenCoef,imag(aFreqjw) );
        return;
    end % if aIsOctave

    % theNumOld = polyval(theNumCoef,aCFreqList);
    % polyval will not take vpa data. So implimenting it with a loop.
    if aIsOctave
        aNum = theNumCoef(1) * ones( 1,length(aFreqjw) );
    else
        aNum = theNumCoef(1) * vpa( ones( 1,length(aFreqjw) ) );
    end
    for iIndex = 2 : length(theNumCoef)
        aNum = aNum .* aFreqjw;
        aNum = theNumCoef(iIndex) + aNum;
    end
    
    % theDenOld = polyval(theDenCoef,aCFreqList);
    % polyval will not take vpa data. So implimenting it with a loop.
    if aIsOctave
        aDen = theDenCoef(1) * ones( 1,length(aFreqjw) );
    else
        aDen = theDenCoef(1) * vpa( ones( 1,length(aFreqjw) ) );
    end
    for iIndex = 2 : length(theDenCoef)
        aDen = aDen .* aFreqjw;
        aDen = theDenCoef(iIndex) + aDen;
    end
    
    theNum = double(aNum);
    theDen = double(aDen);
    theResult = double( aNum ./ aDen );

end % CREval2

function [theResult,theNum,theDen] = EvalMP( theNumCoef,theDenCoef,theW )
% GNU Octave only: evaluate the rational polynomial at s = j*W in mpmath at
% digits() digits, or more if the coefficients carry more, and return doubles.
    aCode = { ...
        'import mpmath'
        'ctx = mpmath.mp.clone()'
        'cs = list(_ins[1]) + list(_ins[2])'
        'ctx.dps = max([int(_ins[0])] + [int(c._prec*0.30103)+5 for c in cs if isinstance(c, sp.Float)])'
        'a = [ctx.mpf(sp.Float(c, ctx.dps)) for c in _ins[1]]'
        'b = [ctx.mpf(sp.Float(c, ctx.dps)) for c in _ins[2]]'
        'out = []'
        'for w in _ins[3].split():'
        '    s = ctx.mpc(0, ctx.mpf(w))'
        '    n = ctx.polyval(a, s); d = ctx.polyval(b, s)'
        '    r = n / d'
        '    out.append("%.17g %.17g %.17g %.17g %.17g %.17g" % (float(ctx.re(r)), float(ctx.im(r)), float(ctx.re(n)), float(ctx.im(n)), float(ctx.re(d)), float(ctx.im(d))))'
        'return " ".join(out),'
        };
    aV = sscanf( pycall_sympy__( aCode,sprintf('%d',digits()),sym(theNumCoef(:).'), ...
        sym(theDenCoef(:).'),sprintf('%.17g ',theW) ),'%f' );
    aV = reshape( aV,6,[] );
    theResult = complex( aV(1,:),aV(2,:) );
    theNum = complex( aV(3,:),aV(4,:) );
    theDen = complex( aV(5,:),aV(6,:) );
end % CREval2 > EvalMP
