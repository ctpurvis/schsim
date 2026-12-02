const std = @import("std");

const Process = struct {
    name: []const u8,
    arrival: u32,
    service: u32,
    remaining: u32,
    wait: u32 = 0,
    start: ?u32 = null, // optional, starts at null
    finished: u32 =0,

    pub fn turnaround(self: *const Process)u32 {
        return self.finished - self.arrival;
    }

    pub fn normalizedturnaround(self: *const Process)f64 {
        const turnaroundtime: f64 = @floatFromInt(self.turnaround());
        const servicetime: f64 =  @floatFromInt(self.service);
        return turnaroundtime / servicetime;
    }

};

const Queue = struct {
    items: std.ArrayList(*Process) = .empty,

    pub fn push(self: *Queue, allocator: std.mem.Allocator, p: *Process) !void {
       try self.items.append(allocator, p);
    }

     pub fn pop(self: *Queue) *Process {
       return self.items.orderedRemove(0);
    }
     pub fn len(self: *const Queue) usize {
        return self.items.items.len;
    }

    pub fn deinit(self: *Queue, allocator: std.mem.Allocator) void {
        self.items.deinit(allocator);
    }
    

};

const Scheduler = struct {
    allocator: std.mem.Allocator,
    mode: []const u8,
    q: u32,
    clock: u32 = 0,
    total_processes: usize,
    arrival: Queue = .{},
    ready: Queue = .{},
    cpu: ?*Process = null,
    finished: Queue = .{},
    slices: u32 =0,

    pub fn select(self: *Scheduler) ?*Process {
        if (self.ready.len()  == 0) return null;

        if (std.mem.eql(u8, self.mode, "FF") or std.mem.eql(u8, self.mode, "RR")) {
            return self.ready.pop();
        }

        var best: usize = 0;
        var i: usize = 1;
        while (i < self.ready.len()) : (i += 1) {
            const current = self.ready.items.items[i];
            const best_p = self.ready.items.items[best];

            if (std.mem.eql(u8, self.mode, "SP")) {
                if (current.service < best_p.service) {
                    best = i;
                }
                } else if (std.mem.eql(u8, self.mode, "SR")) {
                    if (current.remaining < best_p.remaining) {
                    best = i;
                }
            } else if (std.mem.eql(u8, self.mode, "HR")) {
                const cur_wait: f64 = @floatFromInt(current.wait);
                const cur_stime: f64 = @floatFromInt(current.service);
                const cur_ratio = (cur_wait + cur_stime) / cur_stime;

                const best_wait: f64 = @floatFromInt(best_p.wait);
                const best_stime: f64 = @floatFromInt(best_p.service);
                const best_ratio = (best_wait + best_stime) / best_stime;

                if (cur_ratio > best_ratio) {
                    best = i;
                }
            }
        }

        return self.ready.items.orderedRemove(best);
    }
    pub fn tick(self: *Scheduler) !void {

        var i: usize = 0;
        while (i < self.arrival.len()) {
            if (self.arrival.items.items[i].arrival == self.clock) {
                const p = self.arrival.items.orderedRemove(i);
                try self.ready.push(self.allocator, p);
            } else {
                i += 1;
            }
        }
        if (std.mem.eql(u8, self.mode, "SR")) {
            if (self.cpu) |running| {
                for (self.ready.items.items) |waiting| {
                    if (waiting.remaining < running.remaining) {
                        try self.ready.push(self.allocator, running);
                        self.cpu = null;
                        break;
                    }
                }
            }
        }
        if (self.cpu == null) {
            self.cpu = self.select();
            if (self.cpu) |p| {
                if (p.start == null) {
                    p.start = self.clock;
                }
            }
        }
        for (self.ready.items.items) |p| {
            p.wait += 1;
        }

        if (self.cpu) |p| {
            p.remaining -= 1;
            self.slices += 1;

            if (p.remaining == 0) {
                p.finished = self.clock + 1;
                try self.finished.push(self.allocator, p);
                self.cpu = null;
                self.slices = 0;
            }else if (std.mem.eql(u8, self.mode, "RR") and self.slices == self.q) {
                try self.ready.push(self.allocator, p);
                self.cpu = null;
                self.slices = 0;
        }
        }
        self.clock += 1;
    }

};


pub fn main(init: std.process.Init) !void {
    const allocator = init.gpa;
    const io = init.io;
    var mode: []const u8 = "FF"; // using as default
    var q: u32 = 1;
    var infile: []const u8 = "";
    var outfile: []const u8 = "";

    var args = try init.minimal.args.iterateAllocator(allocator);
    defer args.deinit();
    _ = args.next();
    while (args.next()) |arg| {
        if (std.mem.eql(u8, arg, "-v")) {
            continue;
        }else if (std.mem.eql(u8, arg, "-s")) {
            mode = args.next() orelse "FF";
        } else if (std.mem.eql(u8, arg, "-q")) {
            const q_text = args.next() orelse "1";
            q = try std.fmt.parseInt(u32, q_text, 10);
        } else if (infile.len == 0) {
            infile = arg;
        } else {
            outfile = arg;
        }
    }
     const contents = try std.Io.Dir.cwd().readFileAlloc(io, infile, allocator, .limited(1024 * 1024));

    
    var processes: std.ArrayList(Process) = .empty;

    var lines = std.mem.splitScalar(u8, contents, '\n');
    while (lines.next()) |raw_line| {
        const line = std.mem.trim(u8, raw_line, " \r\t");
        if (line.len == 0) continue;

        if (line[0] == '"') {
            var parts = std.mem.tokenizeAny(u8, line, ", \"");
            const name = parts.next() orelse continue;
            const arrival = try std.fmt.parseInt(u32, parts.next() orelse "0", 10);
            const service = try std.fmt.parseInt(u32, parts.next() orelse "0", 10);

            try processes.append(allocator, Process{
                .name = name,
                .arrival = arrival,
                .service = service,
                .remaining = service,
            });
        }
    }


    var sched = Scheduler{
        .allocator = allocator,
        .mode = mode,
        .q = q,
        .total_processes = processes.items.len,
    };

    for (processes.items) |*p| {
        try sched.arrival.push(allocator, p);
    }

    while (sched.finished.len() < sched.total_processes) {
        try sched.tick();
    }
    const out_file = try std.Io.Dir.cwd().createFile(io, outfile, .{});
    defer out_file.close(io);
    
    var out_buf: [4096]u8 = undefined;
    var writer = out_file.writer(io, &out_buf);
    const out = &writer.interface;

    try out.print("\"name\", \"arrival time\", \"service time\", \"start time\", \"total wait time\", \"finish time\", \"turnaround time\", \"normalized turnaround\"\n", .{});

    var total_tat: f64 = 0;
    var total_ntat: f64 = 0;

    for (sched.finished.items.items) |p| {
        const tat = p.turnaround();
        const ntat = p.normalizedturnaround();
        total_tat += @floatFromInt(tat);
        total_ntat += ntat;

        try out.print("\"{s}\", {d}, {d}, {d}, {d}, {d}, {d}, {d:.2}\n", .{
            p.name,
            p.arrival,
            p.service,
            p.start orelse 0,
            p.wait,
            p.finished,
            tat,
            ntat,
        });
    }

    const count: f64 = @floatFromInt(sched.finished.len());
    try out.print("{d:.2}, {d:.2}\n", .{ total_tat / count, total_ntat / count });
    try out.flush();

}
