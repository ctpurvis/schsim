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
