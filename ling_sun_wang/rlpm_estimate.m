function [model,diagnostics] = rlpm_estimate(Y,rfInitial,rfFuture,cfg)
% Y: chronological observed log returns, rows=periods, columns=risky assets.
% All Y rows must use the same interval as the forecast/rebalance periods.
% rfInitial and rfFuture: decimal simple risk-free returns at that interval.
% Section 5.1: VAR(1), GSP, eqs. (5.4)-(5.8).
% Required cfg: T,K,J,delta,seed,support,shockMode,pqSource,piGrid.
% shockMode: 'literal' or 'unitVariance'; pqSource: 'historical' or 'simulated'.
[N,n]=size(Y); T=cfg.T; K=cfg.K; J=cfg.J; delta=cfg.delta;
assert(isreal(Y)&&all(isfinite(Y(:)))&&N>2*n+2);
assert(T>=2&&T==fix(T)&&K>=2&&K==fix(K)&&J>=2&&J==fix(J)&&mod(J,2)==0);
assert(isscalar(delta)&&delta>=0&&delta<=1);
assert(isscalar(cfg.support)&&isfinite(cfg.support)&&cfg.support>0);
assert(isscalar(rfInitial)&&isfinite(rfInitial)&&rfInitial>-1);
rfFuture=rfFuture(:); assert(numel(rfFuture)==T&&all(isfinite(rfFuture))&&all(rfFuture>-1));
X=[ones(N-1,1),Y(1:end-1,:)];
assert(rank(X)==n+1,'VAR design is rank deficient.');
B=X\Y(2:end,:);
nu=B(1,:)'; Phi=B(2:end,:)';
E=Y(2:end,:)-X*B;
E=E-mean(E,1);
Sigma=E'*E/size(E,1);
S=matrixRoot(Sigma);
XiHist=(S\E')';
% Eq. (5.4) probabilities and outcomes; do not silently fix variance.
alpha=zeros(J,n); states=zeros(J,n);
for i=1:n
    ell=(1:J-1)';
    alpha(1:J-1,i)=(ell/J).*(1./ell+2*i/(J*(J-1)*(n+1)));
    alpha(J,i)=1-sum(alpha(1:J-1,i));
    assert(all(alpha(:,i)>0));
    states(:,i)=((-1).^(1:J)').*sqrt(prod(alpha(:,i)))./alpha(:,i);
end
stateVariance=sum(alpha.*states.^2,1);
switch char(cfg.shockMode)
    case 'literal'
        warning('Literal eq. (5.4) may violate unit-variance condition (3.6).');
    case 'unitVariance'
        states=states./sqrt(stateVariance);
    otherwise, error('Choose literal or unitVariance shockMode explicitly.');
end
assert(all(abs(states(:))<=cfg.support),'Discrete shock support exceeds cfg.support.');
rngState=rng; cleanup=onCleanup(@()rng(rngState)); rng(cfg.seed,'twister');
forecast=zeros(n,T); XiSim=zeros(T*K,n); prev=Y(end,:)';
SigmaSim=zeros(n);
for t=1:T
    Z=zeros(n,K);
    for i=1:n
        ix=1+sum(rand(K,1)>cumsum(alpha(1:end-1,i))',2);
        Z(i,:)=states(ix,i)';
    end
    XiSim((t-1)*K+(1:K),:)=Z';
    scenarios=nu+Phi*prev+S*Z;
    forecast(:,t)=mean(scenarios,2);
    centered=scenarios-forecast(:,t);
    SigmaSim=SigmaSim+(centered*centered'/K)/T;
    prev=forecast(:,t);
end
% Eq. (5.8): pool within-period conditional simulated covariance estimates.
SigmaNew=delta*Sigma+(1-delta)*SigmaSim;
Snew=matrixRoot(SigmaNew);
switch char(cfg.pqSource)
    case 'historical', Z=XiHist;
    case 'simulated', Z=XiSim;
    otherwise, error('Choose historical or simulated pqSource explicitly.');
end
% Historical/SIM sample deviations: center; rescale only in unitVariance mode.
Z=Z-mean(Z,1);
if strcmp(cfg.shockMode,'unitVariance')
    Z=Z./sqrt(mean(Z.^2,1));
end
assert(all(isfinite(Z(:)))&&all(abs(Z(:))<=cfg.support), 'Centered estimation sample outside support or degenerate.');
[p,q]=deviations(Z,cfg.piGrid);
% Paper's first-order log-to-gross approximation, including observed Y^0.
mu=1+Y(end,:)'+cumsum(forecast,2);
A=zeros(n,n,T);
for t=1:T, A(:,:,t)=sqrt(t)*Snew; end
R1=exp(Y(end,:)');
R0=(1+rfInitial)*[1;cumprod(1+rfFuture)];
model=struct('mu',mu,'A',A,'R1',R1,'R0',R0,'p',repmat(p,1,T),'q',repmat(q,1,T),'l',cfg.support*ones(n,T),'u',cfg.support*ones(n,T));
diagnostics=struct('nu',nu,'Phi',Phi,'Sigma',Sigma,'SigmaSim',SigmaSim,'SigmaNew',SigmaNew,'forecastLogReturns',forecast,'rawStateVariance',stateVariance,'stateVariance',sum(alpha.*states.^2,1),'stateMean',sum(alpha.*states,1),'alpha',alpha,'states',states,'p',p,'q',q,'pSampleCov',Z'*Z/size(Z,1),'spectralRadius',max(abs(eig(Phi))),'shockMode',cfg.shockMode,'pqSource',cfg.pqSource);
end

function S=matrixRoot(C)
C=(C+C')/2; [V,D]=eig(C); d=diag(D);
assert(all(d>max(d)*1e-12),'Covariance is singular or ill-conditioned; no silent regularization.');
S=V*diag(sqrt(d))*V'; S=(S+S')/2;
end

function [p,q]=deviations(Z,grid)
grid=grid(:); assert(~isempty(grid)&&all(isfinite(grid))&&all(grid>0));
n=size(Z,2); p=zeros(n,1); q=p;
for i=1:n
    z=Z(:,i); sigma=sqrt(mean(z.^2)); p(i)=sigma; q(i)=sigma;
    for k=1:numel(grid)
        b=grid(k);
        x=b*z; xmax=max(x); lp=xmax+log(mean(exp(x-xmax)));
        x=-b*z; xmax=max(x); lq=xmax+log(mean(exp(x-xmax)));
        p(i)=max(p(i),sqrt(max(0,2*lp/b^2)));
        q(i)=max(q(i),sqrt(max(0,2*lq/b^2)));
    end
end
end
