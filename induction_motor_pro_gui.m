function induction_motor_pro_gui
    % Create the main figure 
    fig = uifigure('Name', 'Induction Motor Analysis Tool', 'Position', [100 100 950 720]);
    
    % Main Title
    uilabel(fig, 'Text', '3-Phase Induction Motor & Drive Analysis', ...
        'FontSize', 22, 'FontWeight', 'bold', 'Position', [180 660 650 40]);

    % INPUT PANEL
    uipanel(fig, 'Title', 'Motor Parameters', 'Position', [25 120 350 520]);
    
    labels = {'Voltage (V_LL):', 'Frequency (Hz):', 'Number of Poles:', 'Motor Speed (rpm):', ...
              'Rotational Loss (W):', 'R1 (Ohm):', 'R2 (Ohm):', 'X1 (Ohm):', 'X2 (Ohm):', 'Xm (Ohm):'};
    defaults = [4160, 60, 4, 1725, 3500, 0.521, 1.32, 4.98, 5.32, 136];
    
    inputs = cell(1, 10);
    for i = 1:10
        uilabel(fig, 'Position', [40 590-i*40 130 22], 'Text', labels{i});
        inputs{i} = uieditfield(fig, 'numeric', 'Position', [190 590-i*40 100 22], 'Value', defaults(i));
    end

    % CALCULATE BUTTON 
    btn = uibutton(fig, 'push', 'Text', 'RUN ANALYSIS', ...
        'Position', [75 140 250 45], 'BackgroundColor', [0.1 0.1 0.1], 'FontColor', 'white', ...
        'FontSize', 14, 'FontWeight', 'bold');

    % RESULTS PANEL
    uipanel(fig, 'Title', 'Advanced Thevenin & Steady-State Results', 'Position', [400 480 520 160]);
    results_label = uilabel(fig, 'Text', 'Waiting for calculation...', ...
        'Position', [410 475 500 145], 'FontSize', 13);

    % PLOTS 
    ax1 = uiaxes(fig, 'Position', [400 250 520 210]);
    title(ax1, 'R2 Parameter Variation (Starting Control)');
    xlabel(ax1, 'Speed (rpm)'); ylabel(ax1, 'Torque (Nm)');
    
    ax2 = uiaxes(fig, 'Position', [400 30 520 200]);
    title(ax2, 'V/f Drive Control (Inverter Simulation)');
    xlabel(ax2, 'Speed (rpm)'); ylabel(ax2, 'Torque (Nm)');
    
    % Set callback to the calculation function
    btn.ButtonPushedFcn = @(btn,event) calculate_and_plot(inputs, ax1, ax2, results_label);

    function calculate_and_plot(in, ax1, ax2, res_lbl)
        % Read input values
        Vll = in{1}.Value; f = in{2}.Value; p = in{3}.Value; nm = in{4}.Value;
        Prot = in{5}.Value; R1 = in{6}.Value; R2 = in{7}.Value;
        X1 = in{8}.Value; X2 = in{9}.Value; Xm = in{10}.Value;

        % Basic Variables
        ns = (120 * f) / p;
        s_full = (ns - nm) / ns;
        V1 = Vll / sqrt(3);
        w_s = 2 * pi * ns / 60;
        
        % 1. FULL-LOAD CALCULATIONS
        Z2 = (R2/s_full) + 1j*X2; 
        Zm = 1j*Xm;
        Zp = (Zm * Z2) / (Zm + Z2);
        Zin = R1 + 1j*X1 + Zp;
        I1 = V1 / abs(Zin); 
        PF = cos(angle(Zin));
        
        Pin = 3 * V1 * I1 * PF;
        Pag = 3 * (I1^2) * real(Zp);
        Pconv = Pag * (1 - s_full); 
        Pout = Pconv - Prot;
        eff = (Pout / Pin) * 100;
        T_full = Pconv / (2 * pi * nm / 60);

        % 2. STARTING CALCULATIONS (s = 1)
        Z2_start = R2 + 1j*X2; 
        Zp_start = (Zm * Z2_start) / (Zm + Z2_start);
        Zin_start = R1 + 1j*X1 + Zp_start;
        I_start = V1 / abs(Zin_start);
        Pag_start = 3 * (I_start^2) * real(Zp_start);
        T_start = Pag_start / w_s;

        % 3. THEVENIN EXACT ANALYSIS (Breakdown Torque)
        Zth = (1j*Xm * (R1 + 1j*X1)) / (R1 + 1j*(X1 + Xm));
        Rth = real(Zth); 
        Xth = imag(Zth);
        Vth = V1 * abs(1j*Xm / (R1 + 1j*(X1 + Xm)));
        s_max = R2 / sqrt(Rth^2 + (Xth + X2)^2);
        T_max = (3 * Vth^2) / (2 * w_s * (Rth + sqrt(Rth^2 + (Xth + X2)^2)));
        nm_max = ns * (1 - s_max);

        % TEXT OUTPUTS
        res_lbl.Text = {
            sprintf('FULL LOAD  => P_out: %.2f kW | Eff: %.2f%% | Torque: %.1f Nm', Pout/1000, eff, T_full), ...
            sprintf('STARTING   => Current: %.1f A (%.1fx In) | Torque: %.1f Nm', I_start, I_start/I1, T_start), ...
            '--------------------------------------------------------------------------------------', ...
            sprintf('THEVENIN EXACT ANALYSIS (CRITICAL LIMITS):'), ...
            sprintf('Breakdown (Max) Torque: %.2f Nm', T_max), ...
            sprintf('Pull-out Slip (s_max): %.4f (Motor stalls at %.0f rpm)', s_max, nm_max)
        };

        % PLOT 1: R2 VARIATION (Shifting maximum torque)
        speeds = linspace(1, ns, 150);
        slips = (ns - speeds) ./ ns;
        R2_vals = [R2, R2*2.5, R2*5]; 
        colors_1 = {'#2ca02c', '#1f77b4', '#ff7f0e'}; 
        labels_1 = {sprintf('R2 = %.2f Ohm', R2), sprintf('R2 = %.2f Ohm', R2*2.5), sprintf('R2 = %.2f Ohm', R2*5)};
        
        cla(ax1); hold(ax1, 'on');
        for k = 1:3
            Torque_1 = zeros(size(slips));
            for j = 1:length(slips)
                sj = max(slips(j), 0.0001); 
                Zj2 = (R2_vals(k)/sj) + 1j*X2; 
                Zjp = (Zm * Zj2) / (Zm + Zj2);
                Ij1 = V1 / abs(R1 + 1j*X1 + Zjp);
                Torque_1(j) = (3 * Ij1^2 * real(Zjp)) / w_s;
            end
            plot(ax1, speeds, Torque_1, 'LineWidth', 2.5, 'Color', colors_1{k});
        end
        hold(ax1, 'off'); grid(ax1, 'on'); legend(ax1, labels_1, 'Location', 'southwest');

        % PLOT 2: V/f CONTROL (DRIVE SIMULATION)
        freqs = [f, f*0.75, f*0.5]; % 100%, 75%, and 50% Frequency
        colors_2 = {'#d62728', '#9467bd', '#8c564b'};
        labels_2 = cell(1,3);
        
        cla(ax2); hold(ax2, 'on');
        for k = 1:3
            fk = freqs(k); 
            V1k = V1 * (fk / f); 
            nsk = (120 * fk) / p;
            speeds_k = linspace(1, nsk, 150); 
            slips_k = (nsk - speeds_k) ./ nsk;
            Torque_2 = zeros(size(slips_k));
            
            % Reactances change with frequency
            X1k = X1 * (fk / f); 
            X2k = X2 * (fk / f); 
            Xmk = Xm * (fk / f); 
            
            for j = 1:length(slips_k)
                sj = max(slips_k(j), 0.0001);
                Zj2_k = (R2/sj) + 1j*X2k; 
                Zjp_k = (1j*Xmk * Zj2_k) / (1j*Xmk + Zj2_k);
                Ij1_k = V1k / abs(R1 + 1j*X1k + Zjp_k);
                Torque_2(j) = (3 * Ij1_k^2 * real(Zjp_k)) / (2 * pi * nsk / 60);
            end
            plot(ax2, speeds_k, Torque_2, 'LineWidth', 2.5, 'Color', colors_2{k});
            labels_2{k} = sprintf('%.0f Hz (V/f Constant)', fk);
        end
        hold(ax2, 'off'); grid(ax2, 'on'); legend(ax2, labels_2, 'Location', 'southwest');
    end
end