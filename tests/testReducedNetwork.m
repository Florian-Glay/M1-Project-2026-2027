function testReducedNetwork
root=fileparts(fileparts(mfilename('fullpath'))); addpath(fullfile(root,'src'));
% Two independently known parallel RC branches connected in series.
R=[500 2000]; capacitance=[1e-7 2e-10];
g=1./R;
G=sparse([g(1),-g(1);-g(1),sum(g)]);
C=sparse([capacitance(1),-capacitance(1);-capacitance(1),sum(capacitance)]);
f=logspace(2,10,73)';
expected=R(1)./(1+1i*2*pi*f*R(1)*capacitance(1)) + ...
    R(2)./(1+1i*2*pi*f*R(2)*capacitance(2));
rom=reduceRCNetwork(G,C,[1;0],f,1e-8);
assert(max(abs(rom.impedance./expected-1))<1e-9);
assert(all(rom.poles>=0) && all(rom.residues>=0));
assert(rom.order<=2);
% A lossless series capacitor has a zero DC pole, not a fabricated bulk loss.
G=sparse([g(1),-g(1);-g(1),g(1)]);
expected=R(1)./(1+1i*2*pi*f*R(1)*capacitance(1))+1./(1i*2*pi*f*capacitance(2));
rom=reduceRCNetwork(G,C,[1;0],f,1e-8);
assert(max(abs(rom.impedance./expected-1))<1e-8);
fprintf('PASS: passive modal RC, exact two-branch impedance and zero-conductivity limit.\n');
end
