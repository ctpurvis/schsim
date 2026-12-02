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
        return self.finished -self.arrival;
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

pub fn main() !void {
    const allocator = std.heap.page_allocator;
    var mode: []const u8 = "FF"; // using as default
    var q: u32 = 1;
    var infile: []const u8 = "";
    var outfile: []const u8 = "";

    var args = try std.process.argsWithAllocator(allocator);
    defer args.deinit();
    _ = args.next();
    while (args.next()) |arg| {
        if (std.mem.eql(u8, arg, "-s")) {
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
    const contents = try std.fs.cwd().readFileAlloc(allocator, infile, 1024 * 1024);

    // Store all processes from the file in a list
    var processes: std.ArrayList(Process) = .empty;

    var lines = std.mem.splitScalar(u8, contents, '\n');
    while (lines.next()) |raw_line| {
        const line = std.mem.trim(u8, raw_line, " \r\t");
        if (line.len == 0) continue;

        // Lines starting with '"' are processes; lines starting with ',' are I/O bursts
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





    // Prints to stderr (it's a shortcut based on `std.io.getStdErr()`)
    std.debug.print("All your {s} are belong to us.\n", .{"codebase"});

    // stdout is for the actual output of your application, for example if you
    // are implementing gzip, then only the compressed bytes should be sent to
    // stdout, not any debugging messages.
    var stdout = std.fs.File.stdout().writer(&.{});

    try stdout.interface.print("Run `zig build test` to run the tests.\n", .{});
}

test "simple test" {
    var list = std.ArrayList(i32).init(std.testing.allocator);
    defer list.deinit(); // try commenting this out and see if zig detects the memory leak!
    try list.append(42);
    try std.testing.expectEqual(@as(i32, 42), list.pop());
}
