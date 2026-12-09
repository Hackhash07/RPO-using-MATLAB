function out=rlpm_weekly_backtest(D,cfg,names)
% Expanding history, disjoint T-week plans. Last short block uses prefix
% of a fresh T-week plan, not a shorter target horizon.
[N,n]=size(D.returns); cut=floor(cfg.trainFraction*N);
assert(cut>2*n+2&&N-cut>=cfg.T,'Insufficient train/test weeks.');
assert(numel(D.dates)==N+1&&numel(D.rf)==N&&numel(D.yieldAsOf)==N+1);
assert(isequal(size(D.logReturns),[N,n])&&numel(names)==n);
H=N-cut; modes={'printed','algebraic'};
W=nan(H+1,3); W(1,:)=1;
turn=nan(H,2); fees=turn; weights=cell(1,2); stages=cell(1,2);
status=strings(3,1); status(3)="complete";
for j=1:2
    cfg.objective=modes{j};
    holdings=[]; weights{j}=nan(H,n+1); status(j)="complete";
    logs=struct([]); stage=0;
    for start=1:cfg.T:H
        stage=stage+1; origin=cut+start-1;
        cfg.seed=42+stage-1; % identical random draws for both modes
        currentYield=D.yieldAsOf(origin+1);
        [model,diag]=rlpm_estimate(D.logReturns(1:origin,:),D.rf(origin), ...
            repmat(currentYield*7/365,cfg.T,1),cfg);
        plan=rlpm_solve(model,cfg);
        pre=W(start,j);
        target=plan.initialDollarWeights;
        assert(all(target>=-1e-6)&&abs(sum(target)-1)<1e-6);
        target=max(target,0); target=target/sum(target); % roundoff only
        if start==1
            scale=pre; boundaryFee=0; boundaryTurn=0;
        else
            [scale,boundaryFee,boundaryTurn]=rlpm_boundary(holdings, target,cfg.theta);
        end
        holdings=scale*target; R=model.R1(:);
        kmax=min(cfg.T,H-start+1);
        logentry=struct('origin',D.dates(origin+1),'trainingRows',origin,'plan',plan, ...
            'diagnostics',diag,'boundaryFee',boundaryFee,'weeksExecuted',0,'failedWeek',NaT);
        for k=1:kmax
            ix=start+k-1; rr=D.returns(cut+ix,:)'; rf=D.rf(cut+ix);
            weights{j}(ix,:)=holdings'/sum(holdings);
            R=R.*(1+rr);
            holdings=holdings.*[1+rf;1+rr];
            Wbefore=sum(holdings);
            f=0; tr=0;
            if k<kmax && k<cfg.T
                b=scale*R.*plan.buy(:,k); s=scale*R.*plan.sell(:,k);
                next=[holdings(1)+(1-cfg.theta)*sum(s)-(1+cfg.theta)*sum(b); ...
                    holdings(2:end)+b-s];
                if any(next < -1e-8*max(1,scale))
                    % Actual market scenario violated a planned trade. Stop
                    % rather than borrowing or silently changing the policy.
                    status(j)="infeasible_realized_trade";
                    logentry.failedWeek=D.dates(cut+ix+1);
                    break
                end
                f=cfg.theta*sum(b+s); tr=sum(b+s)/Wbefore;
                assert(abs(sum(next)-(Wbefore-f))<1e-7*max(1,Wbefore));
                holdings=next;
            end
            W(ix+1,j)=sum(holdings);
            fees(ix,j)=f+(k==1)*boundaryFee;
            turn(ix,j)=tr+(k==1)*boundaryTurn;
            logentry.weeksExecuted=k;
        end
        logs(stage)=logentry;
        if status(j)~="complete", break; end
    end
    stages{j}=logs;
end
% Equal-weight, initially invested once; no rebalancing or subsequent costs.
W(:,3)=[1;sum(cumprod(1+D.returns(cut+1:end,:),1),2)/n];
ret=W(2:end,:)./W(1:end-1,:)-1;
rf=D.rf(cut+1:end); series=table(D.dates(cut+1:end),W(:,1),W(:,2),W(:,3), ...
    [NaN;ret(:,1)],[NaN;ret(:,2)],[NaN;ret(:,3)], ...
    'VariableNames',{'Date','PrintedWealth','AlgebraicWealth','EqualWeightWealth','PrintedReturn','AlgebraicReturn','EqualWeightReturn'});
series.RiskFreeReturn=[NaN;rf];
series.PrintedTurnover=[NaN;turn(:,1)]; series.AlgebraicTurnover=[NaN;turn(:,2)];
series.PrintedFee=[NaN;fees(:,1)]; series.AlgebraicFee=[NaN;fees(:,2)];
% Fair metrics use the common contiguous completed prefix only.
common=find(all(isfinite(ret),2),1,'last'); if isempty(common), common=0; end
assert(all(all(isfinite(ret(1:common,:)))),'Non-contiguous results.');
modelNames=["RLPM printed";"RLPM algebraic";"Equal-weight buy-and-hold"];
annualReturn=nan(3,1); annualVol=annualReturn; sharpe=annualReturn; terminal=annualReturn;
maxDD=annualReturn; positive=annualReturn; skew=annualReturn; totalCost=annualReturn;
annualTurn=annualReturn; CAGR=annualReturn; terminal(:)=1;
if common>0
    for j=1:3
        r=ret(1:common,j); ww=W(1:common+1,j); terminal(j)=ww(end);
        annualReturn(j)=52*mean(r); CAGR(j)=ww(end)^(52/common)-1;
        if common>1
            annualVol(j)=sqrt(52)*std(r,0);
            if annualVol(j)>0, sharpe(j)=52*mean(r-rf(1:common))/annualVol(j); end
        end
        maxDD(j)=max(1-ww./cummax(ww)); positive(j)=mean(r>0);
        if common>2 && std(r,1)>0
            z=r-mean(r); skew(j)=mean(z.^3)/(mean(z.^2)^1.5);
        end
        if j<3
            totalCost(j)=sum(fees(1:common,j)); annualTurn(j)=52*mean(turn(1:common,j));
        else, totalCost(j)=0; annualTurn(j)=0; end
    end
end
summary=table(modelNames,status,repmat(common,3,1),terminal,CAGR,annualReturn,annualVol,sharpe,maxDD,positive,skew,totalCost,annualTurn, ...
    'VariableNames',{'Model','Status','ComparableWeeks','TerminalWealth','CAGR','AnnualMeanReturn','AnnualVolatility','Sharpe','MaxDrawdown','PositiveWeekFraction','Skewness','TotalFees','AnnualTurnover'});
out=struct('mode',{modes},'weights',{weights},'stages',{stages},'summary',summary,'series',series, ...
    'trainEnd',D.dates(cut+1),'testEnd',D.dates(end),'trainingWeeks',cut,'testingWeeks',H,'comparableWeeks',common);
end
